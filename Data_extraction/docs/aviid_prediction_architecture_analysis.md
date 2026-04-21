# AViiD Next-Gen Prediction Engine — Full Technical Analysis

## Executive Summary

Your current AViiD Bayesian Toxicity Engine uses a **rule-based ensemble** (RDKit + DeepChem Tox21 MLP + FAERS + PubMed) with hand-tuned Bayesian consensus. This analysis covers the full upgrade path to a **GNN-powered, knowledge-graph-enriched, dose-response simulation engine** that can achieve >90% AE concordance against FAERS and generalize to unpublished NCEs.

---

## 1. Current State Assessment

### What You Have Today

| Component | Technology | Limitation |
|---|---|---|
| Molecular Featurization | ECFP-1024 (Morgan FP) | Loses 3D conformation, stereochemistry, pharmacophore spatial relationships |
| Tox21 Model | DeepChem MultitaskClassifier MLP | ROC-AUC ~0.84 — plateau'd; no graph-level molecular understanding |
| Organ Risk Models | Hand-tuned point-based Bayesian rules | Not learned from data; can't generalize beyond the 20 toxicophores in `TOXICOPHORE_DB` |
| FAERS Integration | Post-hoc validation only | Not used in training loop — wasted signal |
| Knowledge Graph | Neo4j Cypher (Drug → AE → DiffExp edges) | Not connected to the prediction model |
| PK Simulation | Static ADME gating (BBB/Accum/Exposure) | No dose-response curves, no AUC/Cmax simulation |
| KG Storage Target | Google Spanner (planned) | Not yet integrated |

### Current AE Concordance: **25%** (Belinostat run)

> [!IMPORTANT]
> The 25% concordance score tells us the rule-based system catches roughly 1 in 4 known adverse events from FAERS. The target should be **>75%** for marketed drugs and **>60%** for unpublished NCEs.

---

## 2. Recommended Architecture: Multi-Modal GNN + PK Simulation Engine

```mermaid
graph TB
    subgraph "DATA LAYER"
        A[IB PDF Extraction] --> B[Knowledge Graph<br/>Google Spanner Graph]
        C[FAERS Database] --> B
        D[LINCS L1000<br/>Transcriptomics] --> B
        E[ChEMBL / DrugBank] --> B
        F[Tox21 / ToxCast] --> B
    end

    subgraph "FEATURIZATION LAYER"
        B --> G[Molecular Graph<br/>Atom-Bond Topology]
        B --> H[Protein Target<br/>Embeddings]
        B --> I[Gene Expression<br/>Signatures]
        B --> J[Clinical Features<br/>Dose/PK/Demographics]
    end

    subgraph "MODEL LAYER — GNN Core"
        G --> K[MPNN / AttentiveFP<br/>Molecular Encoder]
        H --> L[Protein Language<br/>Model ESM-2]
        I --> M[Gene Set<br/>Enrichment Network]
        J --> N[PK/PD Feature<br/>Encoder]
        K --> O[Multi-Modal<br/>Fusion Layer]
        L --> O
        M --> O
        N --> O
    end

    subgraph "PREDICTION HEADS"
        O --> P[Multi-Organ<br/>Toxicity Classifier]
        O --> Q[Adverse Event<br/>Predictor]
        O --> R[Dose-Response<br/>Simulator]
        O --> S[Drug-Drug<br/>Interaction Predictor]
    end

    subgraph "VALIDATION"
        P --> T[FAERS<br/>Concordance Score]
        Q --> T
        R --> U[PK Simulation<br/>AUC/Cmax/Dose Curves]
    end
```

---

## 3. Approach for Accurate Prediction

### 3.1 Graph Neural Networks (GNN) — Why They're Critical

Your current ECFP-1024 fingerprint flattens a molecule into a fixed-length bit vector, destroying:
- **Substructure context**: Which atoms are *adjacent* to the toxicophore
- **3D pharmacophore geometry**: Spatial arrangement of H-bond donors/acceptors
- **Electronic effects**: Conjugation, resonance, inductive effects across bonds

**GNNs treat molecules as graphs** (atoms = nodes, bonds = edges) and learn hierarchical representations via message passing. This is the single biggest accuracy lever available.

#### GNN Architecture Comparison for Drug Toxicity

| Architecture | Key Innovation | Best For | AUROC on Tox21 |
|---|---|---|---|
| **AttentiveFP** | Graph attention with per-atom learned weights | Multi-task toxicity (your use case) | **0.86–0.89** |
| **MPNN (Message Passing NN)** | Edge-conditioned message functions | Molecular property prediction | 0.85–0.88 |
| **D-MPNN** (Chemprop) | Directed message passing on bonds | ADMET/toxicity | **0.87–0.90** |
| **SchNet / DimeNet++** | 3D geometry-aware (distance, angles) | Conformer-dependent toxicity | 0.83–0.87 |
| **GIN (Graph Isomorphism Network)** | Maximally expressive WL-test equivalent | Graph classification | 0.84–0.87 |

> [!TIP]
> **Recommended primary model: D-MPNN (Chemprop)** or **AttentiveFP** — both outperform ECFP+MLP by 3–6% AUROC on Tox21 and have strong transfer learning support.

### 3.2 Knowledge Graph Integration with GNN

Your Spanner-hosted KG has Drug → AE, Drug → Gene, Drug → Target, Drug → PK edges. This is a **heterogeneous graph** and should be modeled with:

#### Heterogeneous GNN (HeteroGNN) for KG-Enriched Predictions

```
Drug Node Features:
├── Molecular graph embedding (from AttentiveFP/D-MPNN encoder)
├── SMILES-derived fingerprint (ECFP, MACCS)
├── Physicochemical descriptors (MW, LogP, TPSA, HBD, HBA)
└── Dose/PK features (Cmax, AUC, half-life, clearance)

Gene Node Features:
├── Expression logFC from LINCS signatures
├── Gene ontology (GO) annotations
└── Pathway membership (KEGG, Reactome)

Target Node Features:
├── Protein sequence embedding (ESM-2)
├── Binding affinity data (ChEMBL IC50/Ki)
└── Target family classification

AE Node Features:
├── MedDRA SOC/PT hierarchy encoding
├── FAERS case count + PRR (Proportional Reporting Ratio)
└── Seriousness flag (death/hospitalization/disabling)

Edge Types:
├── DRUG → binds → TARGET (weight: binding affinity)
├── DRUG → upregulates/downregulates → GENE (weight: logFC × -log(p))
├── DRUG → causes → AE (weight: FAERS PRR)
├── GENE → involved_in → PATHWAY
├── TARGET → expressed_in → ORGAN
└── AE → mapped_to → ORGAN (MedDRA SOC mapping)
```

**Framework**: Use **PyG (PyTorch Geometric)** `HeteroConv` for heterogeneous message passing, or **DGL** `HeteroGraphConv`.

### 3.3 Training Strategy for Maximum Accuracy

#### Stage 1: Pre-train Molecular Encoder
- **Dataset**: Tox21 (8.8k) + ToxCast (8k) + ChEMBL bioactivity (2M+)
- **Model**: D-MPNN or AttentiveFP
- **Task**: Multi-task classification on 12 Tox21 endpoints + 800+ ToxCast endpoints
- **Goal**: Learn a universal molecular toxicity representation

#### Stage 2: Fine-tune on FAERS-Enriched Data
- **Dataset**: Map ~2,000 FAERS drugs with known AE profiles to their molecular structures
- **Labels**: Multi-label classification → 27 MedDRA System Organ Classes (SOCs)
- **Key**: Use **FAERS disproportionality metrics** (PRR, ROR, EBGM) as soft labels, not binary
- **Architecture**: Molecular encoder (frozen) → Multi-organ classification heads

#### Stage 3: Knowledge Graph Augmented Training
- **Method**: Train HeteroGNN on the Spanner KG
- **Drug embeddings** from Stage 2 become node features
- **Link prediction task**: Drug → AE edges (predict missing AE associations)
- **Node classification task**: Drug → Organ-level toxicity risk

#### Stage 4: PK/PD Dose-Response Simulation
- **Model**: Neural ODE (Ordinary Differential Equation) network
- **Inputs**: Dose, molecular features, clearance, Vd, protein binding
- **Outputs**: AUC(0→∞), Cmax, Tmax curves
- **Training data**: PK studies from IB documents + DrugBank PK tables
- **Dose-AE Mapping**: For each simulated dose → compute predicted Cmax → lookup toxicity threshold from GNN organ scores

---

## 4. Complete Technology Stack

### 4.1 Core ML/DL Libraries

| Category | Library | Version | Purpose |
|---|---|---|---|
| **GNN Framework** | [PyTorch Geometric (PyG)](https://pyg.org) | 2.5+ | Primary GNN library — AttentiveFP, D-MPNN, HeteroGNN |
| **GNN Alternative** | [DGL (Deep Graph Library)](https://dgl.ai) | 2.1+ | Alternative GNN framework, better for large heterogeneous graphs |
| **Molecular GNN** | [Chemprop](https://github.com/chemprop/chemprop) | 2.0+ | State-of-the-art D-MPNN for molecular property prediction |
| **Deep Learning** | PyTorch | 2.2+ | Base DL framework |
| **Cheminformatics** | RDKit | 2024.03+ | Molecular featurization (keep existing) |
| **Cheminformatics** | DeepChem | 2.8+ | Tox21 models, molecular featurizers (keep existing) |
| **PK Simulation** | [torchdiffeq](https://github.com/rtqichen/torchdiffeq) | 0.2+ | Neural ODE solver for dose-response curves |
| **Protein Embeddings** | [ESM-2](https://github.com/facebookresearch/esm) | 2.0 | Target protein sequence embeddings (650M params) |
| **Gene Enrichment** | [GSEApy](https://gseapy.readthedocs.io) | 1.1+ | Gene set enrichment analysis for LINCS data |

### 4.2 Pretrained Models to Leverage

| Model | Provider | Params | What It Does | How You Use It |
|---|---|---|---|---|
| **MolBERT** | BenevolentAI | 85M | SMILES-based molecular representation | Pre-trained encoder for transfer learning |
| **ChemBERTa-2** | DeepChem/Séqoia | 125M | Molecular property prediction from SMILES | Fine-tune on Tox21 + FAERS labels |
| **Uni-Mol** | DP Technology | 48M | 3D molecular representation learning | Best for conformation-sensitive toxicity |
| **ESM-2** | Meta/FAIR | 650M | Protein sequence → embedding | Encode drug target proteins |
| **GNN-FAERS** (train your own) | — | ~5M | Graph-level drug AE prediction | Primary prediction model |
| **TDC Benchmarks** | Harvard | Various | Therapeutics Data Commons pre-built splits | Standardized evaluation on ADMET tasks |

### 4.3 Data Sources & APIs

| Source | Data Type | Size | Integration Method |
|---|---|---|---|
| **FDA FAERS** | Post-market AE reports | 26M+ reports | openFDA API (you already have this) |
| **Tox21** | In-vitro assay results | 8.8k compounds × 12 targets | DeepChem loader (you already have this) |
| **ToxCast** | Extended in-vitro screening | 8k compounds × 800+ assays | EPA ToxCast API / DeepChem |
| **LINCS L1000** | Transcriptomic signatures | 1.3M profiles | clue.io API (you have some) |
| **ChEMBL** | Bioactivity (IC50, Ki, EC50) | 2.4M compounds | ChEMBL API / SQL dump |
| **DrugBank** | Drug-target interactions | 14k drugs | XML download (you have 4,304) |
| **SIDER** | Drug side-effect database | 1.4k drugs × 5.8k AEs | TSV download |
| **STRING** | Protein-protein interactions | 67M interactions | STRING API |
| **Reactome/KEGG** | Biological pathways | 2.6k human pathways | REST API |
| **UniProt** | Protein annotations | 570k reviewed entries | REST API |

### 4.4 Knowledge Graph Layer

| Component | Technology | Purpose |
|---|---|---|
| **Primary Storage** | Google Cloud Spanner | Graph storage with SQL semantics, global consistency |
| **Graph Query Engine** | Spanner Graph (2024 GA) | Cypher-like queries on Spanner |
| **Graph Embedding** | [PyKEEN](https://pykeen.readthedocs.io) | KG embedding models (TransE, RotatE, ComplEx) for link prediction |
| **Graph Visualization** | [Neo4j Bloom](https://neo4j.com/product/neo4j-bloom/) or custom | Interactive exploration (dev/debug) |
| **KG Construction** | Your existing Data Harmonization system | Builds the graph from IB extractions |

### 4.5 PK/PD Simulation Stack

| Tool | Purpose |
|---|---|
| **[PKSim/MoBi](https://www.open-systems-pharmacology.org/)** | Industry-standard PBPK simulation (open-source) |
| **torchdiffeq** | Neural ODE for learned PK models |
| **[SimCYP](https://www.certara.com/software/simcyp-pbpk/)** | Commercial PBPK (if budget allows) |
| **Custom Neural PK** | Train on your IB-extracted PK data (half-life, clearance, Vd, protein binding) |

---

## 5. GNN Implementation Blueprint

### 5.1 Molecular GNN (AttentiveFP) — Your Primary Encoder

```python
import torch
import torch.nn as nn
from torch_geometric.nn import AttentiveFP
from torch_geometric.data import Data
from rdkit import Chem
from rdkit.Chem import AllChem

class AViiDMolecularEncoder(nn.Module):
    """
    AttentiveFP-based molecular encoder for multi-organ toxicity prediction.
    
    Architecture:
        SMILES → Molecular Graph → AttentiveFP (3-layer GNN) → 256-dim embedding
        → Multi-head organ classifiers (Hepatic, Cardiac, Renal, Pulmonary, Neuro, GI)
    """
    def __init__(
        self,
        in_channels=39,        # Atom features (atomic num, degree, formal charge, etc.)
        hidden_channels=256,   # GNN hidden dimension
        out_channels=256,      # Final embedding dimension
        edge_dim=10,           # Bond features (type, conjugated, ring, stereo)
        num_layers=3,          # Message passing iterations
        num_timesteps=2,       # AttentiveFP readout steps
        num_organ_systems=6,   # DILI, Cardiac, Renal, Pulmonary, Neuro, GI
        dropout=0.2,
    ):
        super().__init__()
        
        # Molecular graph encoder (AttentiveFP)
        self.gnn = AttentiveFP(
            in_channels=in_channels,
            hidden_channels=hidden_channels,
            out_channels=out_channels,
            edge_dim=edge_dim,
            num_layers=num_layers,
            num_timesteps=num_timesteps,
            dropout=dropout,
        )
        
        # Multi-task organ toxicity heads
        self.organ_heads = nn.ModuleDict({
            'hepatic':    nn.Sequential(nn.Linear(out_channels, 128), nn.ReLU(), nn.Dropout(dropout), nn.Linear(128, 1)),
            'cardiac':    nn.Sequential(nn.Linear(out_channels, 128), nn.ReLU(), nn.Dropout(dropout), nn.Linear(128, 1)),
            'renal':      nn.Sequential(nn.Linear(out_channels, 128), nn.ReLU(), nn.Dropout(dropout), nn.Linear(128, 1)),
            'pulmonary':  nn.Sequential(nn.Linear(out_channels, 128), nn.ReLU(), nn.Dropout(dropout), nn.Linear(128, 1)),
            'neuro':      nn.Sequential(nn.Linear(out_channels, 128), nn.ReLU(), nn.Dropout(dropout), nn.Linear(128, 1)),
            'gi':         nn.Sequential(nn.Linear(out_channels, 128), nn.ReLU(), nn.Dropout(dropout), nn.Linear(128, 1)),
        })
        
        # Tox21 12-task head (for pre-training compatibility)
        self.tox21_head = nn.Linear(out_channels, 12)
        
    def forward(self, data):
        # data.x: atom features [num_atoms, 39]
        # data.edge_index: bond connectivity [2, num_bonds]
        # data.edge_attr: bond features [num_bonds, 10]
        # data.batch: graph membership indices
        
        # Encode molecular graph → fixed-size embedding
        mol_embedding = self.gnn(
            data.x, data.edge_index, data.edge_attr, data.batch
        )  # [batch_size, 256]
        
        # Multi-organ toxicity predictions
        organ_preds = {}
        for organ, head in self.organ_heads.items():
            organ_preds[organ] = torch.sigmoid(head(mol_embedding))
        
        return mol_embedding, organ_preds
    
    def predict_tox21(self, data):
        """Pre-training task: predict 12 Tox21 endpoints."""
        mol_embedding = self.gnn(
            data.x, data.edge_index, data.edge_attr, data.batch
        )
        return torch.sigmoid(self.tox21_head(mol_embedding))
```

### 5.2 Heterogeneous Knowledge Graph GNN

```python
from torch_geometric.nn import HeteroConv, SAGEConv, GATConv
from torch_geometric.data import HeteroData

class AViiDKnowledgeGraphGNN(nn.Module):
    """
    Heterogeneous GNN operating on the Spanner Knowledge Graph.
    
    Node Types: Drug, Gene, Target, AE, Pathway, Organ
    Edge Types: binds, upregulates, downregulates, causes, involved_in, expressed_in
    """
    def __init__(self, hidden_channels=256, num_layers=3):
        super().__init__()
        
        self.convs = nn.ModuleList()
        for _ in range(num_layers):
            conv = HeteroConv({
                ('drug', 'binds', 'target'):         SAGEConv((-1, -1), hidden_channels),
                ('drug', 'upregulates', 'gene'):     SAGEConv((-1, -1), hidden_channels),
                ('drug', 'downregulates', 'gene'):   SAGEConv((-1, -1), hidden_channels),
                ('drug', 'causes', 'ae'):             GATConv((-1, -1), hidden_channels, heads=4, concat=False),
                ('gene', 'involved_in', 'pathway'):  SAGEConv((-1, -1), hidden_channels),
                ('target', 'expressed_in', 'organ'):  SAGEConv((-1, -1), hidden_channels),
                ('ae', 'mapped_to', 'organ'):          SAGEConv((-1, -1), hidden_channels),
            }, aggr='mean')
            self.convs.append(conv)
        
        # Link prediction head: Drug → AE
        self.ae_predictor = nn.Sequential(
            nn.Linear(hidden_channels * 2, 256),
            nn.ReLU(),
            nn.Dropout(0.3),
            nn.Linear(256, 1),
        )
    
    def forward(self, x_dict, edge_index_dict):
        for conv in self.convs:
            x_dict = conv(x_dict, edge_index_dict)
            x_dict = {key: x.relu() for key, x in x_dict.items()}
        return x_dict
    
    def predict_ae_link(self, drug_emb, ae_emb):
        """Predict probability of Drug → AE edge."""
        combined = torch.cat([drug_emb, ae_emb], dim=-1)
        return torch.sigmoid(self.ae_predictor(combined))
```

### 5.3 Dose-Response Neural ODE Simulator

```python
from torchdiffeq import odeint

class PKNeuralODE(nn.Module):
    """
    Neural ODE for pharmacokinetic dose-response simulation.
    
    Given: dose, molecular features, clearance, Vd, protein binding
    Outputs: Concentration-time curve → AUC, Cmax, Tmax
    """
    def __init__(self, mol_dim=256, pk_dim=8, hidden_dim=128):
        super().__init__()
        
        # ODE dynamics network
        self.ode_func = nn.Sequential(
            nn.Linear(1 + mol_dim + pk_dim, hidden_dim),  # concentration + context
            nn.Tanh(),
            nn.Linear(hidden_dim, hidden_dim),
            nn.Tanh(),
            nn.Linear(hidden_dim, 1),  # dC/dt
        )
        
        self.mol_encoder = nn.Linear(mol_dim, mol_dim)
        
    def dynamics(self, t, state, context):
        """ODE: dC/dt = f(C, molecular_features, PK_params)"""
        combined = torch.cat([state, context], dim=-1)
        return self.ode_func(combined)
    
    def forward(self, dose, mol_embedding, pk_params, time_points):
        """
        Simulate concentration-time profile.
        
        Args:
            dose: initial dose (mg/m²) 
            mol_embedding: 256-dim from GNN encoder
            pk_params: [clearance, Vd, protein_binding, ka, F, ...]
            time_points: tensor of evaluation times (hours)
        
        Returns:
            concentrations: predicted plasma concentration at each time point
            auc: area under curve
            cmax: maximum concentration
        """
        context = torch.cat([self.mol_encoder(mol_embedding), pk_params], dim=-1)
        C0 = dose.unsqueeze(-1)  # Initial concentration
        
        # Integrate ODE
        def odefunc(t, C):
            return self.dynamics(t, C, context)
        
        concentrations = odeint(odefunc, C0, time_points, method='dopri5')
        
        # Compute PK metrics
        cmax = concentrations.max(dim=0).values
        auc = torch.trapezoid(concentrations.squeeze(), time_points)
        
        return concentrations, auc, cmax
```

---

## 6. FAERS Validation Framework

### 6.1 Concordance Scoring (Upgraded from 25% → Target >75%)

```python
# Your current concordance: Simple keyword matching
# Upgraded concordance: MedDRA-hierarchy-aware semantic matching

CONCORDANCE_METHODOLOGY = {
    "Level 1 — Exact Match":     "Predicted PT == FAERS PT (e.g., 'Thrombocytopenia' == 'Thrombocytopenia')",
    "Level 2 — HLT Group Match": "Predicted PT and FAERS PT share same High Level Term (e.g., 'Hepatitis' ↔ 'Hepatic failure')",
    "Level 3 — SOC Match":       "Predicted PT and FAERS PT share same System Organ Class (e.g., anything hepatic)",
    "Level 4 — Semantic Match":  "BioSentVec cosine similarity > 0.7 between predicted and FAERS AE terms",
}
```

### 6.2 Validation Dataset

| Dataset | # Drugs | Source | Purpose |
|---|---|---|---|
| **SIDER 4.1** | 1,430 | Public | Drug-AE pairs with MedDRA coding |
| **FAERS Quarterly** | 2M+/year | openFDA API | Real-world post-market signals |
| **DILIrank** | 1,036 | FDA/NCTR | Gold-standard DILI classification (Most/Less/No/Ambiguous) |
| **eTOX** | 1,947 preclinical | IMI | Preclinical-to-clinical AE translation |
| **OFFSIDES** | 1,332 | Columbia | Off-label drug side effects |

### 6.3 Validation Protocol for Unpublished NCEs

```
Phase A: Retrospective Validation (Marketed Drugs)
  1. Take 500 drugs with known FAERS profiles
  2. Hide FAERS data from model
  3. Predict AEs from molecular structure + KG only
  4. Compute concordance against hidden FAERS truth
  → Target: >75% SOC-level concordance, >50% PT-level

Phase B: Temporal Validation (Time-Split)
  1. Train on drugs approved before 2020
  2. Test on drugs approved 2020-2026
  3. Validate predicted AEs against actual post-market FAERS data
  → This proves the model can predict AEs for "future" drugs

Phase C: Novel NCE Testing
  1. Input: SMILES + IB-extracted data (PK, dose, target)
  2. Model predicts organ-level risk + specific AE terms
  3. Simulate dose-response curves for proposed dosing regimen
  4. Output: AE probability at each dose level with confidence intervals
```

---

## 7. GPU / TPU / Compute Infrastructure

### 7.1 Compute Requirements by Task

| Task | Model Size | Data Size | Min GPU | Recommended GPU | Training Time |
|---|---|---|---|---|---|
| **GNN Pre-training (Tox21+ToxCast)** | ~5M params | 16k molecules | RTX 3090 (24GB) | A100 40GB | 2–4 hours |
| **GNN Fine-tuning (FAERS)** | ~5M params | 2k drugs × 27 SOCs | RTX 3090 | A100 40GB | 1–2 hours |
| **HeteroGNN on KG** | ~20M params | 50k nodes, 500k edges | A100 40GB | A100 80GB | 4–8 hours |
| **ESM-2 Protein Encoding** | 650M params | 3k target proteins | A100 40GB | A100 80GB | 30 min (inference only) |
| **ChemBERTa-2 Fine-tune** | 125M params | 100k SMILES | A100 40GB | A100 80GB | 2–3 hours |
| **Neural ODE PK Simulation** | ~2M params | 500 drugs × PK curves | RTX 3090 | A100 40GB | 1–2 hours |
| **Full Pipeline Inference** | All models | 1 molecule | RTX 3090 | A100 | ~30 seconds |

### 7.2 GPU vs TPU Decision Matrix

| Factor | GPU (NVIDIA A100/H100) | TPU (v4/v5e) |
|---|---|---|
| **GNN Support** | ✅ Excellent — PyG/DGL are GPU-native | ⚠️ Limited — PyG has experimental TPU support via XLA |
| **PyTorch Ecosystem** | ✅ First-class citizen | ⚠️ Requires torch_xla bridge, some ops unsupported |
| **Sparse Operations** | ✅ cuSPARSE optimized | ❌ TPU is dense-compute optimized, sparse ops are slow |
| **Graph Irregular Batching** | ✅ Handles variable-size graphs natively | ❌ TPU requires fixed tensor shapes → padding overhead |
| **Cost (GCP hourly)** | A100 40GB: ~$3.67/hr | TPU v4-8: ~$3.22/hr |
| **Scale-Out Training** | Multi-GPU via DDP | Multi-chip via TPU pods |
| **RDKit/DeepChem Compat** | ✅ Full | ⚠️ CPU-only (preprocessing) |

> [!IMPORTANT]
> **Use GPUs, not TPUs.** GNNs operate on irregular, sparse graph structures with dynamic batching — this is fundamentally incompatible with TPU's fixed-shape, dense-tensor architecture. Every major GNN paper uses GPUs.

### 7.3 Recommended GCP Configuration

```yaml
# DEVELOPMENT / EXPERIMENTATION
Development Instance:
  Machine Type: n1-standard-8 (8 vCPU, 30 GB RAM)
  Accelerator: 1x NVIDIA T4 (16 GB) 
  Cost: ~$1.40/hr
  Use: Prototyping, debugging, small-scale training

# TRAINING
Training Instance:
  Machine Type: a2-highgpu-1g (12 vCPU, 85 GB RAM)
  Accelerator: 1x NVIDIA A100 40GB
  Cost: ~$3.67/hr
  Use: GNN training, fine-tuning, HeteroGNN

# PRODUCTION — Heavy Training
Production Training:
  Machine Type: a2-highgpu-4g (48 vCPU, 340 GB RAM)
  Accelerator: 4x NVIDIA A100 80GB
  Cost: ~$14.68/hr  
  Use: Full pipeline training, ESM-2 inference, large KG

# INFERENCE (Production)
Inference Instance:
  Machine Type: n1-standard-4 (4 vCPU, 15 GB RAM)
  Accelerator: 1x NVIDIA T4 (16 GB)
  Cost: ~$0.95/hr
  Use: Real-time predictions (< 30 sec per molecule)
  Autoscaling: GKE with GPU node pool, min=1, max=4
```

### 7.4 Vertex AI Integration (Recommended for GCP)

```yaml
Training Pipeline:
  - Use Vertex AI Training with custom containers
  - Pre-built PyTorch container: us-docker.pkg.dev/vertex-ai/training/pytorch-gpu.2-2
  - Managed experiments with Vertex AI Experiments
  - Model registry for versioning

Serving:
  - Vertex AI Endpoints with GPU prediction
  - Custom prediction container packaging GNN + PyG
  - Automatic scaling based on request volume
```

---

## 8. Google Spanner Graph Integration

### 8.1 Schema Design for Drug KG in Spanner

```sql
-- Spanner Graph DDL

CREATE TABLE Drugs (
  drug_id       STRING(64) NOT NULL,
  drug_name     STRING(256),
  smiles        STRING(2048),
  inchikey      STRING(128),
  molecular_weight FLOAT64,
  logp          FLOAT64,
  tpsa          FLOAT64,
  chembl_id     STRING(64),
  drugbank_id   STRING(64),
  -- GNN embedding (stored after training)
  gnn_embedding BYTES(MAX),
) PRIMARY KEY (drug_id);

CREATE TABLE Targets (
  target_id     STRING(64) NOT NULL,
  uniprot_id    STRING(32),
  gene_symbol   STRING(64),
  protein_name  STRING(512),
  esm2_embedding BYTES(MAX),
) PRIMARY KEY (target_id);

CREATE TABLE AdverseEvents (
  ae_id         STRING(64) NOT NULL,
  meddra_pt     STRING(256),
  meddra_soc    STRING(256),
  meddra_code   INT64,
  seriousness   STRING(32),
) PRIMARY KEY (ae_id);

CREATE TABLE Genes (
  gene_id       STRING(64) NOT NULL,
  gene_symbol   STRING(64),
  entrez_id     INT64,
  logfc         FLOAT64,
  p_value       FLOAT64,
) PRIMARY KEY (gene_id);

-- Edge tables
CREATE TABLE DrugTargetBindings (
  drug_id       STRING(64) NOT NULL,
  target_id     STRING(64) NOT NULL,
  binding_affinity FLOAT64,
  assay_type    STRING(64),
  CONSTRAINT FK_Drug FOREIGN KEY (drug_id) REFERENCES Drugs(drug_id),
  CONSTRAINT FK_Target FOREIGN KEY (target_id) REFERENCES Targets(target_id),
) PRIMARY KEY (drug_id, target_id);

CREATE TABLE DrugAEAssociations (
  drug_id       STRING(64) NOT NULL,
  ae_id         STRING(64) NOT NULL,
  faers_count   INT64,
  prr           FLOAT64,  -- Proportional Reporting Ratio
  ror           FLOAT64,  -- Reporting Odds Ratio
  ebgm          FLOAT64,  -- Empirical Bayes Geometric Mean
  confidence    FLOAT64,
  source        STRING(32),  -- 'faers', 'sider', 'predicted'
) PRIMARY KEY (drug_id, ae_id);

-- Spanner Graph Property Graph definition
CREATE PROPERTY GRAPH DrugSafetyGraph
  NODE TABLES (
    Drugs, Targets, AdverseEvents, Genes
  )
  EDGE TABLES (
    DrugTargetBindings SOURCE KEY (drug_id) REFERENCES Drugs DESTINATION KEY (target_id) REFERENCES Targets,
    DrugAEAssociations SOURCE KEY (drug_id) REFERENCES Drugs DESTINATION KEY (ae_id) REFERENCES AdverseEvents
  );
```

### 8.2 Querying the Graph for GNN Training Data

```sql
-- Extract Drug → AE edges with disproportionality scores for training labels
GRAPH DrugSafetyGraph
MATCH (d:Drugs)-[r:DrugAEAssociations]->(ae:AdverseEvents)
WHERE r.prr > 2.0 AND r.faers_count > 10
RETURN d.drug_id, d.smiles, ae.meddra_pt, ae.meddra_soc, r.prr, r.ebgm
ORDER BY r.ebgm DESC;

-- Extract multi-hop paths: Drug → Target → Gene → Pathway
GRAPH DrugSafetyGraph  
MATCH (d:Drugs)-[:DrugTargetBindings]->(t:Targets),
      (g:Genes)
WHERE d.drug_id = @drug_id
RETURN d.drug_name, t.gene_symbol, g.logfc, g.p_value;
```

---

## 9. End-to-End Training Pipeline

```mermaid
graph LR
    subgraph "Phase 1: Data Prep (2 weeks)"
        A[Download FAERS<br/>quarterly files] --> B[Map drugs to<br/>SMILES/InChIKey]
        B --> C[Compute PRR/ROR/EBGM<br/>disproportionality]
        C --> D[Build Drug→AE<br/>label matrix]
        D --> E[Load into<br/>Spanner Graph]
    end
    
    subgraph "Phase 2: Pre-training (1 week)"
        F[Tox21 + ToxCast<br/>datasets] --> G[Train AttentiveFP<br/>multi-task]
        G --> H[Evaluate on<br/>TDC ADMET benchmark]
        H --> I[Save pretrained<br/>encoder weights]
    end
    
    subgraph "Phase 3: Fine-tuning (1 week)"
        I --> J[Freeze encoder<br/>add organ heads]
        D --> J
        J --> K[Train on FAERS<br/>drug-AE labels]
        K --> L[Validate on<br/>held-out drugs]
    end
    
    subgraph "Phase 4: KG-GNN (2 weeks)"
        E --> M[Build HeteroData<br/>from Spanner]
        I --> M
        M --> N[Train HeteroGNN<br/>link prediction]
        N --> O[KG-augmented<br/>AE predictions]
    end
    
    subgraph "Phase 5: PK Sim (1 week)"  
        P[IB PK data] --> Q[Train Neural ODE<br/>PK simulator]
        Q --> R[Dose→AUC→Cmax<br/>dose-response curves]
    end

    style A fill:#2d2d2d,stroke:#4ecdc4,color:#fff
    style G fill:#2d2d2d,stroke:#ff6b6b,color:#fff
    style J fill:#2d2d2d,stroke:#ffd93d,color:#fff
    style N fill:#2d2d2d,stroke:#6c5ce7,color:#fff
    style Q fill:#2d2d2d,stroke:#00b894,color:#fff
```

---

## 10. Expected Performance Improvements

| Metric | Current (Rule-Based) | After GNN Upgrade | After KG+GNN | With PK Sim |
|---|---|---|---|---|
| **AE Concordance (FAERS)** | 25% | 55–65% | 70–80% | 75–85% |
| **Tox21 AUROC** | 0.84 (MLP) | 0.88–0.90 (AttentiveFP) | 0.90–0.92 | — |
| **Multi-organ Accuracy** | Heuristic only | 0.82 F1-macro | 0.87 F1-macro | — |
| **Dose-Response Prediction** | ❌ Not available | ❌ Not available | ❌ Not available | ✅ AUC/Cmax curves |
| **Novel NCE Risk Ranking** | Low confidence | Medium confidence | High confidence | Clinical-grade |
| **Inference Time** | ~8 sec/molecule | ~15 sec/molecule | ~25 sec/molecule | ~45 sec/molecule |

---

## 11. Complete `requirements.txt` for the Upgrade

```
# === Core Deep Learning ===
torch>=2.2.0
torchvision>=0.17.0

# === Graph Neural Networks ===
torch-geometric>=2.5.0
torch-scatter>=2.1.0
torch-sparse>=0.6.18
torch-cluster>=1.6.3
dgl>=2.1.0

# === Molecular GNN ===
chemprop>=2.0.0

# === Cheminformatics (existing) ===
rdkit-pypi>=2024.3.1
deepchem>=2.8.0

# === Protein Embeddings ===
fair-esm>=2.0.0

# === Knowledge Graph ===
pykeen>=1.10.0
google-cloud-spanner>=3.40.0

# === PK Simulation ===
torchdiffeq>=0.2.3

# === NLP / Embeddings ===
transformers>=4.37.0
sentence-transformers>=2.3.0

# === Gene Analysis ===
gseapy>=1.1.0
biopython>=1.83

# === Data & Validation ===
pandas>=2.2.0
numpy>=1.26.0
scikit-learn>=1.4.0
scipy>=1.12.0

# === Experiment Tracking ===
wandb>=0.16.0
mlflow>=2.10.0

# === Visualization ===
matplotlib>=3.8.0
seaborn>=0.13.0
plotly>=5.18.0
```

---

## 12. Summary: Action Plan

| Priority | Action | Timeline | Compute Needed |
|---|---|---|---|
| 🔴 **P0** | Set up GCP with A100 GPU instance | Week 1 | — |
| 🔴 **P0** | Download + preprocess FAERS quarterly files → drug-AE matrix | Week 1–2 | CPU |
| 🔴 **P0** | Train AttentiveFP on Tox21+ToxCast (replace current MLP) | Week 2–3 | 1× A100 |
| 🟠 **P1** | Migrate KG from Neo4j to Spanner Graph | Week 2–4 | CPU |
| 🟠 **P1** | Fine-tune GNN on FAERS organ-level labels | Week 3–4 | 1× A100 |
| 🟠 **P1** | Build HeteroGNN on Spanner KG for link prediction | Week 4–6 | 1× A100 |
| 🟡 **P2** | Integrate ESM-2 for protein target embeddings | Week 5–6 | 1× A100 |
| 🟡 **P2** | Train Neural ODE PK simulator | Week 6–7 | 1× A100 |
| 🟢 **P3** | Build dose-response simulation API | Week 7–8 | T4 (inference) |
| 🟢 **P3** | Run temporal validation (pre-2020 train / post-2020 test) | Week 8 | 1× A100 |

> [!CAUTION]
> **Do NOT use TPUs for this workload.** GNN operations (sparse message passing, dynamic graph batching, scatter/gather) are not TPU-friendly. Stick with NVIDIA A100 or H100 GPUs on GCP.
