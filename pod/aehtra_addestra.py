#!/usr/bin/env python3
"""Breve riaddestramento di Aethra con i feedback (LoRA sopra il suo modello).

Impara gli esempi nuovi (esempi_da_imparare.jsonl) ripassando anche una parte
di quelli già imparati, così non dimentica. Continua l'adattatore esistente.
"""
import json, os, random, subprocess, sys

try:
    import torch
    import bitsandbytes  # noqa: F401
    from peft import LoraConfig, PeftModel, get_peft_model, prepare_model_for_kbit_training
except ImportError:
    subprocess.check_call([sys.executable, "-m", "pip", "install", "-q", "peft", "transformers", "accelerate", "bitsandbytes"])
    import torch
    from peft import LoraConfig, PeftModel, get_peft_model, prepare_model_for_kbit_training

# Qwen3.5 è nativamente multimodale (vedi aehtra_server.py per i dettagli):
# usa AutoModelForMultimodalLM + AutoProcessor invece delle classi classiche.
# Import difensivo: se la transformers installata è troppo vecchia, si torna
# alle classi classiche piuttosto che far fallire subito tutto lo script (il
# fallimento resta comunque non fatale: aehtra_avvio.py tratta un riaddestramento
# fallito come "salta questo ciclo", non come un crash del pod).
try:
    from transformers import AutoModelForMultimodalLM as _ClasseModello, AutoProcessor as _ClasseProcessore, BitsAndBytesConfig
    MULTIMODALE = True
except ImportError:
    from transformers import AutoModelForCausalLM as _ClasseModello, AutoTokenizer as _ClasseProcessore, BitsAndBytesConfig
    MULTIMODALE = False

MODELLO = os.environ["MODELLO"]
# Se MODELLO punta a una cartella locale che non esiste ancora (es. non è mai
# stato salvato un merge locale per questo modello), si scarica direttamente
# da Hugging Face usando MODELLO_HF (stessa logica di aehtra_server.py).
if not os.path.isdir(MODELLO):
    MODELLO = os.environ.get("MODELLO_HF", "Qwen/Qwen3.5-9B")
ADATTATORE = os.environ["ADATTATORE"]
FB = os.environ["FB"]
PASSI_PER_ESEMPIO = 2
LR = 1e-4


def leggi(p):
    return [json.loads(r) for r in open(p)] if os.path.exists(p) else []


nuovi = leggi(FB + "/esempi_da_imparare.jsonl")
vecchi = leggi(FB + "/esempi_imparati.jsonl")
dati = nuovi * PASSI_PER_ESEMPIO + random.sample(vecchi, min(len(vecchi), len(nuovi)))
random.shuffle(dati)
print(f"Esempi: {len(nuovi)} nuovi, {min(len(vecchi), len(nuovi))} di ripasso", flush=True)

tok = _ClasseProcessore.from_pretrained(MODELLO)
# 4-bit (QLoRA): il modello intero in bf16 non sta nei 16-20 GB della GPU del pod
bnb = BitsAndBytesConfig(load_in_4bit=True, bnb_4bit_quant_type="nf4", bnb_4bit_compute_dtype=torch.bfloat16,
                         bnb_4bit_use_double_quant=True)
base = _ClasseModello.from_pretrained(MODELLO, quantization_config=bnb, torch_dtype=torch.bfloat16, device_map="cuda")
base = prepare_model_for_kbit_training(base, use_gradient_checkpointing=True)
if os.path.exists(ADATTATORE + "/adapter_config.json"):
    model = PeftModel.from_pretrained(base, ADATTATORE, is_trainable=True)
else:
    # NB: i nomi dei moduli (q_proj ecc.) sono quelli del Qwen3-8B classico.
    # Per Qwen3.5-9B (architettura multimodale) non è confermato che i layer
    # del "backbone" testuale abbiano esattamente questi nomi — se il training
    # fallisce con un errore tipo "target modules not found", vanno controllati
    # con model.named_modules() e aggiornati qui.
    model = get_peft_model(base, LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05, task_type="CAUSAL_LM",
                                            target_modules=["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj"]))
model.train()
opt = torch.optim.AdamW([p for p in model.parameters() if p.requires_grad], lr=LR)

def _msgs_formato(msgs):
    """Converte {role, content:str} nel formato a lista richiesto dal processore
    multimodale di Qwen3.5 (content: [{"type":"text","text":...}]). Per le classi
    classiche (fallback) il content resta una semplice stringa."""
    if not MULTIMODALE:
        return msgs
    return [{"role": m["role"], "content": [{"type": "text", "text": m["content"]}]} for m in msgs]


for i, es in enumerate(dati):
    msgs = _msgs_formato(es["messages"])
    try:
        prima = tok.apply_chat_template(msgs[:-1], tokenize=False, add_generation_prompt=True, enable_thinking=False)
        tutto = tok.apply_chat_template(msgs, tokenize=False, enable_thinking=False)
    except TypeError:
        # enable_thinking potrebbe non essere supportato dal template di questo modello
        prima = tok.apply_chat_template(msgs[:-1], tokenize=False, add_generation_prompt=True)
        tutto = tok.apply_chat_template(msgs, tokenize=False)
    ids_p = tok(prima, add_special_tokens=False)["input_ids"]
    ids = tok(tutto, add_special_tokens=False, truncation=True, max_length=1024)["input_ids"]
    etichette = [-100] * min(len(ids_p), len(ids)) + ids[len(ids_p):]
    x = torch.tensor([ids], device="cuda")
    y = torch.tensor([etichette], device="cuda")
    loss = model(input_ids=x, labels=y).loss
    loss.backward()
    torch.nn.utils.clip_grad_norm_(model.parameters(), 1.0)
    opt.step()
    opt.zero_grad()
    if i % 10 == 0:
        print(f"passo {i + 1}/{len(dati)} perdita {loss.item():.3f}", flush=True)

os.makedirs(ADATTATORE, exist_ok=True)
model.save_pretrained(ADATTATORE)
print("Adattatore salvato in", ADATTATORE, flush=True)
