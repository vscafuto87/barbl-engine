#!/usr/bin/env python3
"""Validatore della knowledge base di Barbl.

Controlla schemi, riferimenti, copertura dei template, coerenza con il contratto
dell'app, regole su fonti e stato provvisorio, e le proprietà statiche dei casi
d'oro. Con --sources-md cerca anche frasi copiate dai Markdown dei libri.

Uso:
    python3 tools/validate.py
    python3 tools/validate.py --sources-md ../../barbl-sources/md   (da kb/, con barbl-sources accanto al repository)
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
from pathlib import Path

import yaml
from jsonschema import Draft202012Validator

ROOT = Path(__file__).resolve().parent.parent
PLACEHOLDER = re.compile(r"\{([A-Za-z][A-Za-z0-9]*)\}")
NGRAM = 8


class Report:
    def __init__(self) -> None:
        self.errors: list[str] = []
        self.warnings: list[str] = []

    def error(self, where: str, msg: str) -> None:
        self.errors.append(f"ERRORE  {where}: {msg}")

    def warn(self, where: str, msg: str) -> None:
        self.warnings.append(f"AVVISO  {where}: {msg}")


def rel(p: Path) -> str:
    return str(p.relative_to(ROOT))


def load_yaml(p: Path):
    with p.open(encoding="utf-8") as f:
        return yaml.safe_load(f)


def load_schema(name: str) -> Draft202012Validator:
    with (ROOT / "schema" / f"{name}.schema.json").open(encoding="utf-8") as f:
        return Draft202012Validator(json.load(f))


def check_schema(r: Report, validator: Draft202012Validator, data, where: str) -> None:
    for e in sorted(validator.iter_errors(data), key=lambda e: list(e.path)):
        path = "/".join(str(x) for x in e.path) or "(radice)"
        r.error(where, f"schema, {path}: {e.message}")


def load_dir(r: Report, folder: str, schema: str, id_key: str, recursive: bool = False):
    validator = load_schema(schema)
    items: dict[str, dict] = {}
    files = sorted((ROOT / folder).glob("**/*.yaml" if recursive else "*.yaml"))
    for p in files:
        data = load_yaml(p)
        check_schema(r, validator, data, rel(p))
        if not isinstance(data, dict) or id_key not in data:
            continue
        key = data[id_key]
        if key in items:
            r.error(rel(p), f"identificativo duplicato '{key}'")
        items[key] = data
        data["_file"] = rel(p)
    return items


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--sources-md", type=Path, help="cartella dei Markdown estratti dai PDF (controllo dei testi copiati)")
    args = ap.parse_args()
    r = Report()

    # Vocabolari e contratto
    muscles_doc = load_yaml(ROOT / "vocab/muscles.yaml")
    muscles = {m["id"]: m for m in muscles_doc["muscles"]}
    set_weights = muscles_doc["setWeights"]
    patterns = {p["id"]: p for p in load_yaml(ROOT / "vocab/patterns.yaml")["patterns"]}
    equipment_doc = load_yaml(ROOT / "vocab/equipment.yaml")
    profile_equipment = {e["id"] for e in equipment_doc["profileEquipment"]}
    gym_types = equipment_doc["gymTypes"]
    plan_schema = json.loads((ROOT / "contract/plan.schema.json").read_text(encoding="utf-8"))
    profile_schema = json.loads((ROOT / "contract/profile.schema.json").read_text(encoding="utf-8"))

    defs = plan_schema.get("$defs", {})
    contract_equipment = set(defs["exercise"]["properties"]["equipment"]["enum"])
    plan_equipment = set(equipment_doc["planEquipment"])
    if plan_equipment != contract_equipment:
        r.error("vocab/equipment.yaml", f"planEquipment diverso dal contratto: {sorted(contract_equipment)}")
    contract_splits = set(plan_schema["properties"]["split"]["enum"])
    contract_parameters = defs["parameters"]
    contract_groups = (contract_parameters or {}).get("properties", {})
    profile_gym_types = set(profile_schema["properties"]["gym"]["properties"]["type"]["enum"])
    if set(gym_types) != profile_gym_types:
        r.error("vocab/equipment.yaml", f"gymTypes diversi dal profilo del contratto: {sorted(profile_gym_types)}")
    for gt, items in gym_types.items():
        for e in items:
            if e not in profile_equipment:
                r.error("vocab/equipment.yaml", f"'{e}' in gymTypes.{gt} non è in profileEquipment")

    proximity = equipment_doc.get("supersetProximity") or {}
    for e in proximity.get("portableRequires", []):
        if e not in profile_equipment:
            r.error("vocab/equipment.yaml", f"'{e}' in supersetProximity.portableRequires non è in profileEquipment")
    for e in proximity.get("sharedStation", []):
        if e not in plan_equipment:
            r.error("vocab/equipment.yaml", f"'{e}' in supersetProximity.sharedStation non è in planEquipment")

    # File
    sources = load_dir(r, "sources", "source", "id")
    principles = load_dir(r, "principles", "principle", "id", recursive=True)
    exercises = load_dir(r, "exercises", "exercise", "id", recursive=True)
    templates = load_dir(r, "templates", "template", "id")
    prescriptions = load_dir(r, "prescriptions", "prescription", "id")
    parameters = load_dir(r, "parameters", "parameter", "group")
    rationales = load_dir(r, "rationales", "rationale", "ruleId")
    emphases = load_dir(r, "emphasis", "emphasis", "id")
    conflicts_doc = load_yaml(ROOT / "conflicts.yaml")
    check_schema(r, load_schema("conflicts"), conflicts_doc, "conflicts.yaml")
    conflicts = {c["id"]: c for c in conflicts_doc.get("conflicts", [])}

    for kind, items, key in (("sources", sources, "id"), ("rationales", rationales, "ruleId")):
        for k, d in items.items():
            if Path(d["_file"]).stem != k:
                r.error(d["_file"], f"il nome del file deve essere '{k}.yaml'")
    for k, d in exercises.items():
        if Path(d["_file"]).stem != k:
            r.error(d["_file"], f"il nome del file deve essere '{k}.yaml'")
        if Path(d["_file"]).parent.name != d["pattern"]:
            r.error(d["_file"], f"l'esercizio sta nella cartella del suo pattern '{d['pattern']}'")
    for k, d in parameters.items():
        if Path(d["_file"]).stem != k:
            r.error(d["_file"], f"il nome del file deve essere '{k}.yaml'")

    # Fonti
    for k, s in sources.items():
        if s["use"] == "public" and "url" not in s and "reference" not in s:
            r.warn(s["_file"], "fonte pubblica senza url né riferimento bibliografico")
        if s["use"] == "internal" and "url" in s:
            r.warn(s["_file"], "fonte interna con url: non va mostrata nell'app")

    # Principi
    for k, p in principles.items():
        where = p["_file"]
        if Path(where).parent.name != p["topic"]:
            r.error(where, f"il principio sta nella cartella del suo tema '{p['topic']}'")
        for s in p["sources"]:
            if s["id"] not in sources:
                r.error(where, f"fonte inesistente '{s['id']}'")
        for c in p.get("conflicts", []):
            ref = c["with"].split("#")[-1]
            if c["with"].startswith("conflicts.yaml") and ref not in conflicts:
                r.error(where, f"conflitto inesistente '{ref}'")
        if p["status"] == "confirmed":
            primary_full = any(
                s["access"] == "full_text" and sources.get(s["id"], {}).get("tier", 5) <= 3 for s in p["sources"]
            )
            if not primary_full:
                r.error(where, "confermato senza una fonte primaria (tier 1-3) letta nel testo completo")
            if not p["reviewedBy"]:
                r.error(where, "confermato senza revisione del coach (reviewedBy)")
        if p["evidence"] == "design" and not any(s["id"] == "barbl-design" for s in p["sources"]):
            r.error(where, "un principio di design deve citare la fonte 'barbl-design'")

    # Esercizi
    for k, e in exercises.items():
        where = e["_file"]
        if e["equipment"] not in plan_equipment:
            r.error(where, f"equipment '{e['equipment']}' non è nel contratto")
        if e["pattern"] not in patterns:
            r.error(where, f"pattern inesistente '{e['pattern']}'")
        elif patterns[e["pattern"]]["mechanics"] != e["mechanics"]:
            r.error(where, "mechanics diverso da quello del pattern")
        for req in e["requires"]:
            if req not in profile_equipment:
                r.error(where, f"attrezzatura '{req}' non è nel vocabolario del profilo")
        for m in [e["muscles"]["primary"], *e["muscles"]["secondary"]]:
            if m not in muscles:
                r.error(where, f"muscolo inesistente '{m}'")
        for s in e["substitutes"]:
            if s not in exercises:
                r.error(where, f"sostituto inesistente '{s}'")
            elif s == k:
                r.error(where, "un esercizio non può sostituire se stesso")
        tech = e.get("technique")
        if tech is None:
            r.error(where, "manca la scheda tecnica (technique)")
        else:
            for s in tech["sources"]:
                if s["id"] not in sources:
                    r.error(where, f"technique: fonte inesistente '{s['id']}'")
            if tech["status"] == "confirmed" and not tech["reviewedBy"]:
                r.error(where, "technique: una scheda confermata richiede reviewedBy")
        if e["loading"]["whenLoadUnknown"] == "trial_set" and e["equipment"] != "barbell":
            r.error(where, "la serie di prova vale solo per i bilancieri (decisione A4 dell'app)")

    def available(ex: dict, gym: list[str]) -> bool:
        return set(ex["requires"]) <= set(gym)

    # Prescrizioni e template
    for k, pr in prescriptions.items():
        for role, v in pr["roles"].items():
            if v["reps"]["min"] > v["reps"]["max"]:
                r.error(pr["_file"], f"{role}: reps.min maggiore di reps.max")
    for k, t in templates.items():
        where = t["_file"]
        if t["split"] not in contract_splits:
            r.error(where, f"split '{t['split']}' non è nel contratto")
        session_ids = [s["id"] for s in t["sessions"]]
        if len(set(session_ids)) != len(session_ids):
            r.error(where, "id di seduta duplicati")
        if sorted(t["defaultSchedule"].values()) != sorted(session_ids):
            r.error(where, "defaultSchedule deve avere ogni seduta una volta sola")
        if len(t["defaultSchedule"]) != t["daysPerWeek"]:
            r.error(where, "defaultSchedule non ha daysPerWeek giorni")
        for p in t["principles"]:
            if p not in principles:
                r.error(where, f"principio inesistente '{p}'")
        for s in t.get("structureSources", []):
            if s["id"] not in sources:
                r.error(where, f"fonte inesistente '{s['id']}'")
        # Stacco da terra e sumo (esercizi con repsCeiling) al più in una seduta del template, così non
        # tornano due volte nella settimana (P-HINGE-FLOOR).
        heavy_floor: dict[str, set[str]] = {}
        for sess in t["sessions"]:
            for block in sess["blocks"]:
                for slot in block["slots"]:
                    for c in slot["candidates"]:
                        if c in exercises and exercises[c].get("repsCeiling"):
                            heavy_floor.setdefault(c, set()).add(sess["id"])
        for c, sids in sorted(heavy_floor.items()):
            if len(sids) > 1:
                r.error(where, f"'{c}' è candidato in più sedute ({', '.join(sorted(sids))}): al più una (P-HINGE-FLOOR)")
        for sess in t["sessions"]:
            for bi, block in enumerate(sess["blocks"]):
                if block["type"] == "single" and len(block["slots"]) != 1:
                    r.error(where, f"{sess['id']} blocco {bi + 1}: un blocco single ha un solo slot")
                if block["type"] == "superset" and len(block["slots"]) < 2:
                    r.error(where, f"{sess['id']} blocco {bi + 1}: un superset ha almeno due slot")
                if block["type"] == "superset" and not block.get("label"):
                    r.error(where, f"{sess['id']} blocco {bi + 1}: un superset ha una label")
                for slot in block["slots"]:
                    if slot["pattern"] not in patterns:
                        r.error(where, f"{sess['id']}: pattern inesistente '{slot['pattern']}'")
                    for c in slot["candidates"]:
                        if c not in exercises:
                            r.error(where, f"{sess['id']}: candidato inesistente '{c}'")
                    if slot["candidates"] and slot["candidates"][0] in exercises:
                        if exercises[slot["candidates"][0]]["pattern"] != slot["pattern"]:
                            r.error(where, f"{sess['id']}: il primo candidato deve avere il pattern dello slot")
                    for gt, gym in gym_types.items():
                        if not any(c in exercises and available(exercises[c], gym) for c in slot["candidates"]):
                            r.error(where, f"{sess['id']}, slot {slot['pattern']}: nessun candidato per la palestra '{gt}'")

    # Tecniche dell'ultima serie (lastSet, livello avanzato): stesse regole di `_checkLastSets` del motore.
    max_techniques = parameters.get("intensityTechniques", {}).get("engineConstraints", {}).get("maxTechniquesPerSession")
    for k, t in templates.items():
        where = t["_file"]
        for sess in t["sessions"]:
            extended = 0
            for bi, block in enumerate(sess["blocks"]):
                for si, slot in enumerate(block["slots"]):
                    last = slot.get("lastSet")
                    if last is None:
                        continue
                    ctx = f"{sess['id']} blocco {bi + 1} slot {si + 1}: lastSet {last}"
                    if slot["role"] == "main":
                        r.error(where, f"{ctx} vietato su role main")
                    if last in ("drop_set", "myo_reps"):
                        if slot["role"] != "accessory":
                            r.error(where, f"{ctx} solo su role accessory")
                        if block["type"] != "single":
                            r.error(where, f"{ctx} solo in un blocco single")
                        extended += 1
                    for gt, gym in gym_types.items():
                        first = next((exercises[c] for c in slot["candidates"] if c in exercises and available(exercises[c], gym)), None)
                        if first and first.get("heavyCompound"):
                            r.error(where, f"{ctx}: il primo candidato per la palestra '{gt}' ({first['id']}) è heavyCompound")
                        elif first and first.get("noFailure"):
                            # Il motore toglie la tecnica; meglio un candidato adatto prima, se esiste.
                            r.warn(where, f"{ctx}: per la palestra '{gt}' il primo candidato ({first['id']}) è noFailure e resta senza tecnica")
                        elif first and last in ("drop_set", "myo_reps") and first.get("mechanics") != "isolation":
                            r.warn(where, f"{ctx}: per la palestra '{gt}' il primo candidato ({first['id']}) non è un isolamento e riceve il cedimento")
            if extended:
                if not isinstance(max_techniques, int):
                    r.error("parameters/intensityTechniques.yaml", f"manca engineConstraints.maxTechniquesPerSession ma {k}.{sess['id']} ha drop_set o myo_reps")
                elif extended > max_techniques:
                    r.error(where, f"{sess['id']}: {extended} slot con drop_set o myo_reps, al più {max_techniques}")

    # Enfasi (M1-M2 del piano dell'enfasi): un file per valore di `emphasis` del profilo, al massimo
    # due sedute per template e uno slot per seduta, slot complementari con candidati per ogni palestra.
    emphasis_enum = profile_schema["properties"].get("emphasis", {}).get("items", {}).get("enum", [])
    if set(emphases) != set(emphasis_enum):
        r.error("emphasis/", f"serve un file per ogni valore di emphasis del profilo {sorted(emphasis_enum)}, trovati {sorted(emphases)}")
    for k, em in emphases.items():
        where = em["_file"]
        if Path(where).stem != k:
            r.error(where, f"il nome del file deve essere '{k}.yaml'")
        for m in em["muscles"]:
            if m not in muscles:
                r.error(where, f"muscolo inesistente '{m}'")
        for pid in em["principles"]:
            if pid not in principles:
                r.error(where, f"principio inesistente '{pid}'")
            elif not em["provisional"] and principles[pid]["status"] != "confirmed":
                r.error(where, f"non provvisoria ma il principio '{pid}' non è confermato")
        for tid, placements in em["placements"].items():
            if tid not in templates:
                r.error(where, f"template inesistente '{tid}'")
                continue
            t = templates[tid]
            sessions_by_id = {sess["id"]: sess for sess in t["sessions"]}
            roles_needed = [p for p in prescriptions.values() if set(p["appliesTo"]) & set(t["goals"])]
            seen: set[str] = set()
            for pl in placements:
                sid = pl["session"]
                ctx = f"{tid}.{sid}"
                if sid not in sessions_by_id:
                    r.error(where, f"{tid}: seduta inesistente '{sid}'")
                    continue
                if sid in seen:
                    r.error(where, f"{ctx}: al massimo uno slot per seduta")
                seen.add(sid)
                slot = pl["slot"]
                if slot["pattern"] not in patterns:
                    r.error(where, f"{ctx}: pattern inesistente '{slot['pattern']}'")
                for c in slot["candidates"]:
                    if c not in exercises:
                        r.error(where, f"{ctx}: candidato inesistente '{c}'")
                first = exercises.get(slot["candidates"][0])
                if first:
                    if first["pattern"] != slot["pattern"]:
                        r.error(where, f"{ctx}: il primo candidato deve avere il pattern dello slot")
                    if first["muscles"]["primary"] not in em["muscles"]:
                        r.error(where, f"{ctx}: il primo candidato non allena come primario un muscolo del distretto")
                for gt, gym in gym_types.items():
                    if not any(c in exercises and available(exercises[c], gym) for c in slot["candidates"]):
                        r.error(where, f"{ctx}, slot {slot['pattern']}: nessun candidato per la palestra '{gt}'")
                for pr in roles_needed:
                    if slot["role"] not in pr["roles"]:
                        r.error(where, f"{ctx}: ruolo '{slot['role']}' assente dalla prescrizione '{pr['id']}'")
    if emphases and "EMPHASIS" not in rationales:
        r.error("rationales/", "manca la motivazione 'EMPHASIS' degli esercizi aggiunti per enfasi")

    # Estensioni dei template (P-TIME-EXTEND): sedute esistenti, pattern e candidati validi, un candidato
    # per ogni palestra, ruolo presente in ogni prescrizione del template, e il tetto di volume in belowBand.
    has_extensions = False
    for tid, t in templates.items():
        # Estensioni senza candidati per una palestra: una riga riassuntiva per template.
        skipped: dict[str, set[str]] = {}
        skipped_count = 0
        sessions_by_id = {sess["id"]: sess for sess in t["sessions"]}
        roles_needed = [p for p in prescriptions.values() if set(p["appliesTo"]) & set(t["goals"])]
        for i, ex_ in enumerate(t.get("extensions", [])):
            has_extensions = True
            ctx = f"{tid}.extensions[{i}]"
            where = t["_file"]
            if ex_["session"] not in sessions_by_id:
                r.error(where, f"{ctx}: seduta inesistente '{ex_['session']}'")
                continue
            slot = ex_["slot"]
            if slot["pattern"] not in patterns:
                r.error(where, f"{ctx}: pattern inesistente '{slot['pattern']}'")
            for c in slot["candidates"]:
                if c not in exercises:
                    r.error(where, f"{ctx}: candidato inesistente '{c}'")
            first = exercises.get(slot["candidates"][0])
            if first and first["pattern"] != slot["pattern"]:
                r.error(where, f"{ctx}: il primo candidato deve avere il pattern dello slot")
            for gt, gym in gym_types.items():
                if not any(c in exercises and available(exercises[c], gym) for c in slot["candidates"]):
                    # Il motore salta in silenzio un'estensione senza candidati (P-TIME-EXTEND): dalla
                    # KB 0.26.0 è ammesso per i distretti che una palestra non può allenare (abduttori e
                    # adduttori senza macchine né cavi), ma si segnala.
                    skipped.setdefault(slot["pattern"], set()).add(gt)
                    skipped_count += 1
            for pr in roles_needed:
                if slot["role"] not in pr["roles"]:
                    r.error(where, f"{ctx}: ruolo '{slot['role']}' assente dalla prescrizione '{pr['id']}'")
        if skipped:
            detail = "; ".join(f"{pat} ({', '.join(sorted(gts))})" for pat, gts in sorted(skipped.items()))
            r.warn(t["_file"], f"{skipped_count} estensioni senza candidati per una palestra, si saltano: {detail}")
    if has_extensions:
        if "TIME-EXTEND" not in rationales:
            r.error("rationales/", "manca la motivazione 'TIME-EXTEND' degli esercizi aggiunti dalle estensioni")
        if not isinstance(parameters.get("belowBand", {}).get("values", {}).get("bandMax"), (int, float)):
            r.error("parameters/belowBand.yaml", "manca bandMax, il tetto di volume delle estensioni")

    # Parametri e contratto
    for group, spec in contract_groups.items():
        if group not in parameters:
            if group in (contract_parameters or {}).get("required", []):
                r.error("parameters/", f"manca il gruppo obbligatorio del contratto '{group}'")
            continue
        p = parameters[group]
        required = [f for f in spec.get("required", []) if f not in ("provisional", "ruleId", "source")]
        for f in required:
            if f not in p["values"]:
                r.error(p["_file"], f"manca il campo '{f}' richiesto dal contratto")
        allowed = set(spec.get("properties", {}))
        for f in p["values"]:
            if allowed and f not in allowed:
                r.error(p["_file"], f"campo '{f}' sconosciuto al contratto")
        if "ruleId" in spec.get("required", []) and "ruleId" not in p:
            r.error(p["_file"], "il contratto richiede ruleId")
    for k, p in parameters.items():
        where = p["_file"]
        if p["target"] == "parameters" and k not in contract_groups:
            r.error(where, f"gruppo '{k}' sconosciuto al contratto")
        for pid in p["principles"]:
            if pid not in principles:
                r.error(where, f"principio inesistente '{pid}'")
                continue
            pr = principles[pid]
            if not p["provisional"]:
                if pr["status"] != "confirmed":
                    r.error(where, f"non provvisorio ma il principio '{pid}' non è confermato")
                if any(c["status"] == "open" for c in pr.get("conflicts", [])):
                    r.error(where, f"non provvisorio ma il principio '{pid}' ha un conflitto aperto")
    pe = parameters.get("photoEmphasis")
    if pe:
        v = pe["values"]
        emphasis_values = set(profile_schema["properties"]["emphasis"]["items"]["enum"])
        max_items = profile_schema["properties"]["emphasis"].get("maxItems", 2)
        analysis_regions = {"shoulders", "chest", "back", "arms", "core", "quadriceps", "hamstrings", "glutes", "calves"}
        mapped = [x["region"] for x in v.get("regions", [])]
        if len(set(mapped)) != len(mapped):
            r.error(pe["_file"], "regions: regione ripetuta")
        for x in v.get("regions", []):
            if x["region"] not in analysis_regions:
                r.error(pe["_file"], f"regions: regione sconosciuta '{x['region']}'")
            if x["emphasis"] not in emphasis_values:
                r.error(pe["_file"], f"regions: '{x['emphasis']}' non è un valore di emphasis del profilo")
        for x in v.get("notEmphasizable", []):
            if x not in analysis_regions or x in mapped:
                r.error(pe["_file"], f"notEmphasizable: '{x}' sconosciuta o anche in regions")
        if v.get("minConfidence") not in ("low", "medium", "high"):
            r.error(pe["_file"], "minConfidence deve essere low, medium o high")
        if not isinstance(v.get("maxEmphasis"), int) or not 1 <= v["maxEmphasis"] <= max_items:
            r.error(pe["_file"], f"maxEmphasis deve essere un intero tra 1 e {max_items}")
        if not 0 <= v.get("minDoneOverPlanned", -1) <= v.get("maxDoneOverPlanned", -2):
            r.error(pe["_file"], "minDoneOverPlanned deve essere tra 0 e maxDoneOverPlanned")
        for k in ("minPlannedWeeklySets", "maxExtraWeeklySets"):
            if not isinstance(v.get(k), (int, float)) or v[k] < 0:
                r.error(pe["_file"], f"{k} deve essere un numero non negativo")
        for rid in ("SUGGEST", "NO-EVIDENCE", "NO-DATA", "DATA-DISAGREES", "NO-ROOM", "MORE-VOLUME"):
            if f"PHOTO-EMPHASIS-{rid}" not in rationales:
                r.error("rationales/", f"manca la motivazione 'PHOTO-EMPHASIS-{rid}'")
    meso = parameters.get("mesocycle")
    if meso:
        weeks = meso["values"].get("weeks", [])
        if [w["number"] for w in weeks] != list(range(1, len(weeks) + 1)):
            r.error(meso["_file"], "settimane non numerate da 1 in ordine")
        deload = parameters.get("deload")
        last = weeks[-1] if weeks else None
        if deload and last and last["type"] == "deload" and last["rirTarget"] != deload["values"]["rirTarget"]:
            r.error(meso["_file"], "il RIR della settimana di scarico è diverso da parameters/deload")

    # Motivazioni
    rule_ids = {p["ruleId"] for p in parameters.values() if "ruleId" in p}
    for rid in sorted(rule_ids):
        if rid not in rationales:
            r.error("rationales/", f"manca la motivazione di '{rid}'")
    every = [ra for ra in rationales.values() if ra.get("everyExercise")]
    for ra in every:
        if ra.get("level") != "set":
            r.error(ra["_file"], "everyExercise è ammesso solo su una motivazione di livello 'set'")
    if not every:
        r.error("rationales/", "nessuna motivazione ha everyExercise: il motore non avrebbe le regole da mostrare")
    for k, ra in rationales.items():
        where = ra["_file"]
        it, en = ra["text"]["it"], ra["text"]["en"]
        if set(PLACEHOLDER.findall(it)) != set(PLACEHOLDER.findall(en)):
            r.error(where, "italiano e inglese usano segnaposto diversi")
        for lang, t in (("it", it), ("en", en)):
            if t.count("**") % 2:
                r.error(where, f"marcatore ** non chiuso ({lang})")
        bold_it = re.findall(r"\*\*(.*?)\*\*", it)
        bold_en = re.findall(r"\*\*(.*?)\*\*", en)
        if sorted(PLACEHOLDER.findall(" ".join(bold_it))) != sorted(PLACEHOLDER.findall(" ".join(bold_en))):
            r.error(where, "italiano e inglese marcano in grassetto segnaposto diversi")
        principle_ids: list[str] = []
        if "sourcesFrom" in ra:
            group = ra["sourcesFrom"].split("/", 1)[1]
            if group not in parameters:
                r.error(where, f"sourcesFrom punta a un gruppo inesistente '{group}'")
            else:
                principle_ids = parameters[group]["principles"]
        else:
            principle_ids = ra["principles"]
        shown = set()
        for pid in principle_ids:
            if pid not in principles:
                r.error(where, f"principio inesistente '{pid}'")
                continue
            for s in principles[pid]["sources"]:
                src = sources.get(s["id"])
                if src and src["use"] == "public" and src.get("url"):
                    shown.add(s["id"])
        if not shown:
            r.warn(where, "nessuna fonte pubblica con url da mostrare nel «Perché?»")

    # Conflitti
    for k, c in conflicts.items():
        for b in c["between"]:
            if b.startswith("P-") and b not in principles:
                r.error("conflicts.yaml", f"{k}: principio inesistente '{b}'")

    # Casi d'oro
    check_golden(r, principles, exercises, templates, prescriptions, parameters, muscles, set_weights, gym_types, patterns, emphases)

    # Testi copiati
    if args.sources_md:
        check_copied_text(r, args.sources_md)

    for w in r.warnings:
        print(w)
    for e in r.errors:
        print(e)
    counts = (
        f"{len(sources)} fonti, {len(principles)} principi, {len(exercises)} esercizi, "
        f"{len(templates)} template, {len(parameters)} gruppi di parametri, {len(rationales)} motivazioni, "
        f"{len(emphases)} enfasi"
    )
    if r.errors:
        print(f"\n{len(r.errors)} errori, {len(r.warnings)} avvisi ({counts})")
        return 1
    print(f"\nKB valida: {counts}; {len(r.warnings)} avvisi")
    return 0


def for_experience(items: list[dict], experience: str) -> list[dict]:
    """Come pickForExperience del motore: gli elementi che dichiarano l'esperienza del profilo
    (`experience`), altrimenti quelli senza il campo."""
    declared = [x for x in items if experience in x.get("experience", [])]
    return declared or [x for x in items if "experience" not in x]


def check_golden(r, principles, exercises, templates, prescriptions, parameters, muscles, set_weights, gym_types, patterns, emphases):
    golden_validator = load_schema("golden")
    for gp in sorted((ROOT / "golden").glob("*.yaml")):
        g = load_yaml(gp)
        where = rel(gp)
        check_schema(r, golden_validator, g, where)
        profile = json.loads((ROOT / g["profile"]).read_text(encoding="utf-8"))
        gym = profile["gym"]["equipment"]
        matching = for_experience([
            t for t in templates.values()
            if t["daysPerWeek"] == profile["daysPerWeek"] and profile["goal"] in t["goals"]
        ], profile["experience"])
        if "notCovered" in g["expect"]:
            # Caso d'oro di un profilo che il motore non copre (per esempio 6 giorni senza il livello
            # avanzato): nessun template deve sceglierlo, il resto del caso non si controlla.
            if matching:
                r.error(where, f"atteso non coperto, ma il template {matching[0]['id']} copre il profilo")
            continue
        if len(matching) != 1:
            r.error(where, f"servono un solo template per il profilo, trovati {len(matching)}")
            continue
        t = matching[0]
        pres = for_experience([p for p in prescriptions.values() if profile["goal"] in p["appliesTo"]], profile["experience"])
        if len(pres) != 1:
            r.error(where, f"servono una sola prescrizione per l'obiettivo, trovate {len(pres)}")
            continue
        pr = pres[0]
        exp = g["expect"]
        if exp.get("split") and t["split"] != exp["split"]:
            r.error(where, f"split {t['split']} invece di {exp['split']}")
        if exp.get("sessions") and len(t["sessions"]) != exp["sessions"]:
            r.error(where, f"{len(t['sessions'])} sedute invece di {exp['sessions']}")
        if exp.get("scheduleDays") and sorted(t["defaultSchedule"]) != sorted(exp["scheduleDays"]):
            r.error(where, f"giorni {sorted(t['defaultSchedule'])} invece di {sorted(exp['scheduleDays'])}")
        meso_values = parameters["mesocycle"]["values"]
        # Le settimane dell'esperienza del profilo, se la KB ne ha (weeksByExperience, livello avanzato).
        weeks = meso_values.get("weeksByExperience", {}).get(profile["experience"], meso_values["weeks"])
        # Le settimane di carico non scendono sotto il RIR minimo del livello di esperienza (P-RIR-BEGINNER).
        min_rir = parameters["mesocycle"]["values"].get("minRirTargetByExperience", {}).get(profile["experience"])
        if min_rir is not None:
            weeks = [
                dict(w, rirTarget=max(w["rirTarget"], min_rir)) if w["type"] == "load" and w["rirTarget"] is not None else w
                for w in weeks
            ]
        m = exp.get("mesocycle", {})
        if m.get("weeks") and len(weeks) != m["weeks"]:
            r.error(where, f"{len(weeks)} settimane invece di {m['weeks']}")
        if m.get("lastWeekType") and weeks[-1]["type"] != m["lastWeekType"]:
            r.error(where, "l'ultima settimana non è di scarico")
        for wk, rir in m.get("rirTargetByWeek", {}).items():
            if weeks[int(wk) - 1]["rirTarget"] != rir:
                r.error(where, f"RIR della settimana {wk} diverso da {rir}")

        chosen: dict[str, dict] = {}
        weekly: dict[str, float] = {k: 0.0 for k in muscles}
        emph_weekly: dict[str, float] = {k: 0.0 for k in muscles}
        max_rir = max(w["rirTarget"] for w in weeks if w["rirTarget"] is not None)
        max_minutes = profile["sessionDurationMin"]
        per_set = pr["timeBudget"]["minutesPerSet"]

        def timed(role):
            # Serie che contano nella durata stimata (countsTowardDuration, predefinito vero).
            return role["sets"] if role.get("countsTowardDuration", True) else 0

        def available(ex, gym_):
            return set(ex["requires"]) <= set(gym_)

        def pick_for(slot):
            # Come il motore: un esercizio loadFallback (piegamenti) solo se lo slot non offre altro.
            pool = [exercises[c] for c in slot["candidates"] if c in exercises and set(exercises[c]["requires"]) <= set(gym)]
            loaded = [x for x in pool if not x.get("loadFallback")]
            pool = loaded or pool
            return pool[0] if pool else None

        def add_volume(pick, sets):
            weekly[pick["muscles"]["primary"]] += sets * set_weights["primary"]
            for sec in pick["muscles"]["secondary"]:
                weekly[sec] += sets * set_weights["secondary"]

        session_sets: dict[str, int] = {}
        optional_sets: dict[str, int] = {}  # seduta -> serie del finisher facoltativo
        optional_picks: dict[str, list] = {}  # seduta -> (esercizio, serie) del finisher
        session_ids: dict[str, set] = {}
        session_patterns: dict[str, set] = {}
        technique_minutes = pr["timeBudget"].get("techniqueMinutes", {})
        session_extra: dict[str, int] = {}  # seduta -> minuti delle tecniche dell'ultima serie

        def last_set_of(slot, pick):
            # Come effectiveLastSet del motore: niente tecnica su un multiarticolare pesante; con la
            # forza resta solo il cedimento.
            # Niente tecnica neanche su un esercizio rischioso vicino al cedimento (noFailure); drop set e
            # myo-reps solo sugli isolamenti, altrove diventano il cedimento.
            last = slot.get("lastSet")
            if not last or pick.get("heavyCompound") or pick.get("noFailure"):
                return None
            if profile["goal"] == "strength" and last != "failure":
                return None
            if last in ("drop_set", "myo_reps") and pick.get("mechanics") != "isolation":
                return "failure"
            return last

        removal_rank = {"core": 0, "accessory": 1, "secondary": 2}
        for sess in t["sessions"]:
            session_ids[sess["id"]] = set()
            session_patterns[sess["id"]] = set()
            sets_in_session = 0
            # Taglio per la durata (fitToDuration del motore, P-TIME-TRIM): si tolgono gli slot del ruolo
            # più sacrificabile, l'ultimo nella seduta, finché serie e tecniche stanno nel tempo.
            kept = [slot for block in sess["blocks"] for slot in block["slots"]]

            def minutes_of(slots):
                total = 0
                for sl in slots:
                    total += timed(pr["roles"][sl["role"]]) * per_set
                    pk = pick_for(sl)
                    lst = last_set_of(sl, pk) if pk else None
                    total += technique_minutes.get(lst, 0) if lst else 0
                return total

            while minutes_of(kept) > max_minutes:
                best = None
                for i, sl in enumerate(kept):
                    rank = removal_rank.get(sl["role"])
                    if rank is None or not pr["roles"][sl["role"]].get("countsTowardDuration", True):
                        continue
                    if best is None or rank <= removal_rank[kept[best]["role"]]:
                        best = i
                if best is None:
                    break
                kept.pop(best)
            kept_ids = {id(sl) for sl in kept}
            extra = 0
            # Slot facoltativi (ruolo con optional, il finisher di P-CORE-FINISHER). Un ruolo con
            # countsTowardDuration falso non conta nel tempo ed entra sempre; altrimenti il motore lo toglie
            # per primo quando la seduta non sta nel tempo (fitToDuration) e qui entra solo se ci sta.
            # Solo gli slot rimasti dopo il taglio, come `kept`.
            required_sets = sum(
                timed(pr["roles"][slot["role"]])
                for slot in kept
                if not pr["roles"][slot["role"]].get("optional")
            )
            for block in sess["blocks"]:
                for slot in block["slots"]:
                    if id(slot) not in kept_ids:
                        continue
                    role = pr["roles"][slot["role"]]
                    if role.get("optional"):
                        if (required_sets + optional_sets.get(sess["id"], 0) + timed(role)) * per_set > max_minutes:
                            continue
                    pick = pick_for(slot)
                    if not pick:
                        r.error(where, f"{sess['id']}: nessun esercizio disponibile per lo slot {slot['pattern']}")
                        continue
                    reps = slot.get("repsOverride", role["reps"])
                    ceiling = pick.get("repsCeiling")  # P-HINGE-FLOOR, come il motore
                    if ceiling and reps["max"] > ceiling["max"]:
                        reps = ceiling
                    chosen[pick["id"]] = {"role": slot["role"], "reps": reps}
                    sets_in_session += timed(role)
                    if role.get("optional"):
                        optional_sets[sess["id"]] = optional_sets.get(sess["id"], 0) + timed(role)
                        optional_picks.setdefault(sess["id"], []).append((pick, role["sets"]))
                    add_volume(pick, role["sets"])
                    session_ids[sess["id"]].add(pick["id"])
                    session_patterns[sess["id"]].add(pick["pattern"])
                    lst = last_set_of(slot, pick)
                    if lst:
                        extra += technique_minutes.get(lst, 0)
            session_sets[sess["id"]] = sets_in_session
            session_extra[sess["id"]] = extra
        # Enfasi, come il motore: in ordine di profilo e di placement, uno slot entra solo se la seduta
        # resta entro la durata (M3); altrimenti si salta.
        applied: dict[str, list[str]] = {}  # seduta -> esercizi aggiunti per enfasi, in ordine
        for em_id in profile.get("emphasis", []):
            em = emphases.get(em_id)
            if not em:
                r.error(where, f"enfasi senza file '{em_id}'")
                continue
            for pl in em["placements"].get(t["id"], []):
                pick = pick_for(pl["slot"])
                if not pick or pl["session"] not in session_sets:
                    continue
                sets = pr["roles"][pl["slot"]["role"]]["sets"]
                if (session_sets[pl["session"]] + timed(pr["roles"][pl["slot"]["role"]])) * per_set + session_extra[pl["session"]] > max_minutes:
                    # L'enfasi vince sul finisher facoltativo: se senza ci sta, il finisher salta.
                    tail = optional_sets.get(pl["session"], 0)  # serie del finisher che contano nel tempo
                    if not tail or (session_sets[pl["session"]] - tail + sets) * per_set + session_extra[pl["session"]] > max_minutes:
                        continue
                    session_sets[pl["session"]] -= tail
                    optional_sets[pl["session"]] = 0
                    for opick, osets in optional_picks.pop(pl["session"], []):
                        add_volume(opick, -osets)  # osets: serie vere, per il volume
                        session_ids[pl["session"]].discard(opick["id"])
                        session_patterns[pl["session"]].discard(opick["pattern"])
                session_sets[pl["session"]] += timed(pr["roles"][pl["slot"]["role"]])
                add_volume(pick, sets)
                # Come il motore: le serie dell'enfasi non contano nel tetto delle estensioni.
                emph_weekly[pick["muscles"]["primary"]] += sets * set_weights["primary"]
                for sec in pick["muscles"]["secondary"]:
                    emph_weekly[sec] += sets * set_weights["secondary"]
                session_ids[pl["session"]].add(pick["id"])
                session_patterns[pl["session"]].add(pick["pattern"])
                chosen.setdefault(pick["id"], {"role": pl["slot"]["role"], "reps": pr["roles"][pl["slot"]["role"]]["reps"]})
                applied.setdefault(pl["session"], []).append(pick["id"])
        # Estensioni (P-TIME-EXTEND), come il motore ma col primo candidato disponibile: prima quelle dei
        # distretti scelti, poi nell'ordine della KB; entrano se la seduta resta nel tempo, non ha già il
        # pattern e nessun muscolo dell'esercizio supera il tetto di belowBand.
        cap = parameters["belowBand"]["values"]["bandMax"]
        cap = parameters["belowBand"].get("engineConstraints", {}).get("bandMaxByExperience", {}).get(profile.get("experience"), cap)
        emphasised = {m for em_id in profile.get("emphasis", []) if em_id in emphases for m in emphases[em_id]["muscles"]}

        def is_emphasised(ext):
            first = exercises.get(ext["slot"]["candidates"][0])
            return bool(first) and first["muscles"]["primary"] in emphasised

        extensions = list(t.get("extensions", []))
        extensions = [e for e in extensions if is_emphasised(e)] + [e for e in extensions if not is_emphasised(e)]
        used_week = {x for ids in session_ids.values() for x in ids}
        for ext in extensions:
            sid, slot = ext["session"], ext["slot"]
            role = pr["roles"].get(slot["role"])
            if not role or sid not in session_sets:
                continue
            if (session_sets[sid] + timed(role)) * per_set + session_extra[sid] > max_minutes:
                continue
            if slot["pattern"] in session_patterns[sid] and not ext.get("allowRepeatPattern"):
                continue
            equipped = [exercises[c] for c in slot["candidates"] if c in exercises and available(exercises[c], gym)]
            equipped = [x for x in equipped if not x.get("loadFallback")] or equipped
            pool = [x for x in equipped if x["id"] not in session_ids[sid]]
            if not pool:
                continue
            pick = next((x for x in pool if x["id"] not in used_week), pool[0])
            trial = dict(weekly)
            trial[pick["muscles"]["primary"]] += role["sets"] * set_weights["primary"]
            for sec in pick["muscles"]["secondary"]:
                trial[sec] += role["sets"] * set_weights["secondary"]
            if any(trial[m] - emph_weekly[m] > cap for m in [pick["muscles"]["primary"], *pick["muscles"]["secondary"]]):
                continue
            weekly.update(trial)
            session_sets[sid] += timed(role)
            session_ids[sid].add(pick["id"])
            session_patterns[sid].add(pick["pattern"])
            used_week.add(pick["id"])
        for sid, sets_in_session in session_sets.items():
            minutes = sets_in_session * per_set + session_extra[sid]
            if minutes > max_minutes:
                r.error(where, f"{sid}: circa {minutes} minuti, oltre i {max_minutes} del profilo")
        want_applied = exp.get("emphasisExercises")
        if want_applied is not None:
            want = {k: list(v) for k, v in want_applied.items()}
            if applied != want:
                r.error(where, f"esercizi aggiunti per enfasi {applied} invece di {want}")
        elif applied:
            r.error(where, f"esercizi aggiunti per enfasi {applied} senza emphasisExercises in expect")
        ws = exp.get("weeklySetsAtLeast", {})
        if ws:
            if ws.get("counting") != "fractional":
                r.error(where, "il controllo statico conta solo le serie frazionarie")
            for mus, minimum in ws["values"].items():
                if weekly.get(mus, 0) < minimum:
                    r.error(where, f"{mus}: {weekly.get(mus, 0):g} serie frazionarie, minimo {minimum}")
        known = {k["exerciseId"]: k for k in profile.get("knownLoads", [])}
        trial = parameters["trialLoad"]
        cap = trial.get("engineConstraints", {}).get("maxRepsPlusRir")
        for ex_id, want in exp.get("initialLoad", {}).items():
            if ex_id not in chosen:
                r.error(where, f"'{ex_id}' non è tra gli esercizi scelti per il profilo")
                continue
            kl = known.get(ex_id)
            if want["source"] == "profile":
                if not kl or kl.get("kg") != want["kg"]:
                    r.error(where, f"'{ex_id}': carico {want['kg']} atteso dal profilo")
            elif want["source"] == "trial_set":
                if exercises[ex_id]["loading"]["whenLoadUnknown"] != "trial_set":
                    r.error(where, f"'{ex_id}': l'esercizio non ammette la serie di prova")
                if cap is not None and chosen[ex_id]["reps"]["min"] + max_rir > cap:
                    r.error(where, f"'{ex_id}': ripetizioni minime + RIR massimo oltre {cap}, niente serie di prova")
        print(f"{where}: " + ", ".join(f"{k} {v:g}" for k, v in weekly.items() if v) + " (serie frazionarie a settimana)")


def check_copied_text(r: Report, md_dir: Path) -> None:
    def words(s: str) -> list[str]:
        return re.findall(r"[a-zà-ù0-9]+", s.lower())

    files = sorted(md_dir.expanduser().glob("*.md"))
    if not files:
        # Un percorso sbagliato non deve passare in silenzio come «nessun testo copiato».
        r.error("--sources-md", f"nessun Markdown in {md_dir}")
        return
    grams: set[tuple[str, ...]] = set()
    for f in files:
        w = words(f.read_text(encoding="utf-8", errors="ignore"))
        grams.update(tuple(w[i:i + NGRAM]) for i in range(len(w) - NGRAM + 1))

    def strings(node):
        if isinstance(node, str):
            yield node
        elif isinstance(node, dict):
            for v in node.values():
                yield from strings(v)
        elif isinstance(node, list):
            for v in node:
                yield from strings(v)

    for p in sorted(ROOT.glob("**/*.yaml")):
        # Titoli, autori e url delle fonti compaiono legittimamente nelle bibliografie dei libri.
        if p.relative_to(ROOT).parts[0] in ("golden", "sources"):
            continue
        for s in strings(load_yaml(p)):
            w = words(s)
            for i in range(len(w) - NGRAM + 1):
                if tuple(w[i:i + NGRAM]) in grams:
                    r.error(rel(p), f"sequenza copiata da una fonte: «{' '.join(w[i:i + NGRAM])}»")
                    break


if __name__ == "__main__":
    sys.exit(main())
