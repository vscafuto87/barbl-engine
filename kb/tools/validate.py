#!/usr/bin/env python3
"""Validatore della knowledge base di Barbly.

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

# Tecniche dell'ultima serie che valgono solo su accessory in un blocco single (come extendedLastSets del motore).
EXTENDED_LAST_SETS = ("drop_set", "myo_reps", "lengthened_partials")

ROOT = Path(__file__).resolve().parent.parent
PLACEHOLDER = re.compile(r"\{([A-Za-z][A-Za-z0-9]*)\}")
NGRAM = 8
# Pattern degli arti inferiori pesanti: al più uno per superset (P-SUPERSET-COMPOUND).
HEAVY_LEG_PATTERNS = {"squat", "hinge", "lunge"}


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

    for e in proximity.get("crowdedRequires", []):
        if e not in profile_equipment:
            r.error("vocab/equipment.yaml", f"'{e}' in supersetProximity.crowdedRequires non è in profileEquipment")
    for e in proximity.get("leavesStation", []):
        if e not in exercises:
            r.error("vocab/equipment.yaml", f"'{e}' in supersetProximity.leavesStation non è un esercizio")
    for key, need in (("cableStations", "cables"), ("benchPositions", "bench")):
        seen_ids = set()
        for group, ids in (proximity.get(key) or {}).items():
            for e in ids:
                if e not in exercises:
                    r.error("vocab/equipment.yaml", f"'{e}' in supersetProximity.{key}.{group} non è un esercizio")
                elif need not in exercises[e]["requires"]:
                    r.error("vocab/equipment.yaml", f"'{e}' in supersetProximity.{key}.{group} non richiede '{need}'")
                if e in seen_ids:
                    r.error("vocab/equipment.yaml", f"'{e}' è due volte in supersetProximity.{key}")
                seen_ids.add(e)

    # howTo dei principi: stessi passi nelle due lingue e segnaposto solo dai
    # parametri delle tecniche (per gli intervalli nomeMin e nomeMax).
    tech_values = (parameters.get("intensityTechniques") or {}).get("values", {})
    tech_names = set()
    for k, v in tech_values.items():
        if isinstance(v, dict) and set(v) == {"min", "max"}:
            tech_names |= {k + "Min", k + "Max"}
        else:
            tech_names.add(k)
    for pid, d in principles.items():
        how = d.get("howTo")
        if not how:
            continue
        if len(how["it"]) != len(how["en"]):
            r.error(d["_file"], "howTo: numero di passi diverso tra it ed en")
        for i, (a, b) in enumerate(zip(how["it"], how["en"])):
            pa, pb = set(re.findall(r"\{(\w+)\}", a)), set(re.findall(r"\{(\w+)\}", b))
            if pa != pb:
                r.error(d["_file"], f"howTo[{i}]: segnaposto diversi tra it ed en")
            for name in pa - tech_names:
                r.error(d["_file"], f"howTo[{i}]: segnaposto '{name}' non è in intensityTechniques")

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
        # Vale per ogni obiettivo, con le varianti byGoal degli slot (P-STRENGTH-STRUCTURE).
        for goal in t["goals"]:
            heavy_floor: dict[str, set[str]] = {}
            for sess in t["sessions"]:
                for block in sess["blocks"]:
                    for slot in block["slots"]:
                        for c in for_goal(slot, goal)["candidates"]:
                            if c in exercises and exercises[c].get("repsCeiling"):
                                heavy_floor.setdefault(c, set()).add(sess["id"])
            for c, sids in sorted(heavy_floor.items()):
                if len(sids) > 1:
                    r.error(where, f"{goal}: '{c}' è candidato in più sedute ({', '.join(sorted(sids))}): al più una (P-HINGE-FLOOR)")
        # Coppie dei superset corti (P-SUPERSET-SHORT): sedute e pattern dei blocchi singoli del template.
        for pair in t.get("shortSupersets", {}).get("pairs", []):
            sess = next((s for s in t["sessions"] if s["id"] == pair["session"]), None)
            if sess is None:
                r.error(where, f"shortSupersets: seduta inesistente '{pair['session']}'")
                continue
            singles = {v["pattern"] for b in sess["blocks"] if b["type"] == "single" for base in b["slots"] for v in variants(base)}
            for pat in pair["patterns"]:
                if pat not in singles:
                    r.error(where, f"shortSupersets {sess['id']}: nessun blocco singolo con il pattern '{pat}'")
        for sess in t["sessions"]:
            for bi, block in enumerate(sess["blocks"]):
                if block["type"] == "single" and len(block["slots"]) != 1:
                    r.error(where, f"{sess['id']} blocco {bi + 1}: un blocco single ha un solo slot")
                if block["type"] == "superset" and len(block["slots"]) < 2:
                    r.error(where, f"{sess['id']} blocco {bi + 1}: un superset ha almeno due slot")
                if block["type"] == "superset" and not block.get("label"):
                    r.error(where, f"{sess['id']} blocco {bi + 1}: un superset ha una label")
                # Mai un esercizio principale in superset, mai due pattern degli arti inferiori pesanti nello
                # stesso superset, per ogni obiettivo dopo byGoal (P-SUPERSET-COMPOUND).
                if block["type"] == "superset":
                    for goal in t["goals"]:
                        slots = [for_goal(x, goal) for x in block["slots"]]
                        if any(x["role"] == "main" for x in slots):
                            r.error(where, f"{sess['id']} superset {block.get('label')} ({goal}): uno slot main non va in superset")
                        legs = [x["pattern"] for x in slots if x["pattern"] in HEAVY_LEG_PATTERNS]
                        if len(legs) > 1:
                            r.error(where, f"{sess['id']} superset {block.get('label')} ({goal}): due pattern di gambe pesanti ({', '.join(legs)})")
                for slot in [v for base in block["slots"] for v in variants(base)]:
                    for goal in slot.get("byGoal", {}):
                        if goal not in t["goals"]:
                            r.error(where, f"{sess['id']}: byGoal '{goal}' fuori dagli obiettivi del template")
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
                for si, slot in [(i, v) for i, base in enumerate(block["slots"]) for v in variants(base)]:
                    last = slot.get("lastSet")
                    if last is None:
                        continue
                    ctx = f"{sess['id']} blocco {bi + 1} slot {si + 1}: lastSet {last}"
                    if slot["role"] == "main":
                        r.error(where, f"{ctx} vietato su role main")
                    if last in EXTENDED_LAST_SETS:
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
                        elif first and last in EXTENDED_LAST_SETS and first.get("mechanics") != "isolation":
                            r.warn(where, f"{ctx}: per la palestra '{gt}' il primo candidato ({first['id']}) non è un isolamento e riceve il cedimento")
                        elif first and last == "lengthened_partials" and not first.get("lengthenedPartials"):
                            r.warn(where, f"{ctx}: per la palestra '{gt}' il primo candidato ({first['id']}) non regge i parziali e riceve il cedimento")
            if extended:
                if not isinstance(max_techniques, int):
                    r.error("parameters/intensityTechniques.yaml", f"manca engineConstraints.maxTechniquesPerSession ma {k}.{sess['id']} ha drop_set, myo_reps o lengthened_partials")
                elif extended > max_techniques:
                    r.error(where, f"{sess['id']}: {extended} slot con drop_set, myo_reps o lengthened_partials, al più {max_techniques}")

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

    # Riserve delle limitazioni (P-SQUAT-RESERVE): pattern ed esercizi della KB.
    for pat, ids in parameters.get("limitations", {}).get("values", {}).get("reservesByPattern", {}).items():
        if pat not in patterns:
            r.error("limitations", f"reservesByPattern: pattern sconosciuto '{pat}'")
        for ex_id in ids:
            if ex_id not in exercises:
                r.error("limitations", f"reservesByPattern.{pat}: esercizio sconosciuto '{ex_id}'")

    # Testi mostrati alle persone: apostrofo tipografico, come nell'interfaccia dell'app.
    def straight(node) -> bool:
        if isinstance(node, str):
            return "'" in node
        if isinstance(node, dict):
            return any(straight(v) for v in node.values())
        return isinstance(node, list) and any(straight(v) for v in node)

    for folder in ("exercises", "rationales", "principles", "templates", "emphasis", "vocab"):
        for path in sorted((ROOT / folder).glob("**/*.yaml")):
            doc = load_yaml(path)
            if isinstance(doc, dict):
                doc = {k: v for k, v in doc.items() if k != "sources"}
            if straight(doc):
                r.error(rel(path), "apostrofo dritto in un testo: usa ’")

    # Famiglie e varianti poco comuni (P-VARIANT-FAMILY, P-BEGINNER-FAMILIAR): esercizi della KB con lo
    # stesso muscolo, ognuno in una sola famiglia.
    choice = parameters.get("exerciseChoice", {}).get("values", {})
    family_of = {}
    for fam, ids in choice.get("families", {}).items():
        muscles_of = set()
        for ex_id in ids:
            ex = exercises.get(ex_id)
            if ex is None:
                r.error("exerciseChoice", f"families.{fam}: esercizio sconosciuto '{ex_id}'")
                continue
            if ex_id in family_of:
                r.error("exerciseChoice", f"families.{fam}: '{ex_id}' sta già in '{family_of[ex_id]}'")
            family_of[ex_id] = fam
            muscles_of.add(ex["muscles"]["primary"])
        if len(muscles_of) > 1:
            r.error("exerciseChoice", f"families.{fam}: muscoli primari diversi {sorted(muscles_of)}")
    for ex_id in choice.get("uncommon", []):
        if ex_id not in exercises:
            r.error("exerciseChoice", f"uncommon: esercizio sconosciuto '{ex_id}'")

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
    # Gli identificativi delle regole scritti come valori (nextCycle, stall).
    for p in parameters.values():
        for f, v in p["values"].items():
            if f.endswith("RuleId") and isinstance(v, str):
                rule_ids.add(v)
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


def for_goal(slot: dict, goal: str) -> dict:
    """Come KbSlot.forGoal del motore: i campi di byGoal[goal] sostituiscono quelli dello slot; un
    campo con null toglie il valore (P-STRENGTH-STRUCTURE)."""
    override = slot.get("byGoal", {}).get(goal)
    if override is None:
        return slot
    merged = {k: v for k, v in {**slot, **override}.items() if k != "byGoal" and v is not None}
    return merged


def variants(slot: dict) -> list[dict]:
    """Lo slot e le sue varianti per obiettivo, già unite."""
    return [slot] + [for_goal(slot, g) for g in slot.get("byGoal", {})]


def for_experience(items: list[dict], experience: str) -> list[dict]:
    """Come pickForExperience del motore: gli elementi che dichiarano l'esperienza del profilo
    (`experience`), altrimenti quelli senza il campo."""
    declared = [x for x in items if experience in x.get("experience", [])]
    return declared or [x for x in items if "experience" not in x]


def check_golden(r, principles, exercises, templates, prescriptions, parameters, muscles, set_weights, gym_types, patterns, emphases):
    golden_validator = load_schema("golden")
    families = parameters.get("exerciseChoice", {}).get("values", {}).get("families", {})
    family_of = {ex_id: fam for fam, ids in families.items() for ex_id in ids}

    def alike(ex_id, others) -> bool:
        # P-VARIANT-FAMILY, come il motore: due esercizi quasi uguali non stanno nella stessa seduta.
        return ex_id in family_of and any(family_of.get(o) == family_of[ex_id] for o in others)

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
        max_rir = max(w["rirTarget"] for w in weeks if w["rirTarget"] is not None)
        max_minutes = profile["sessionDurationMin"]
        budget = pr["timeBudget"]
        model = budget.get("perExercise")
        technique_minutes = budget.get("techniqueMinutes", {})
        band_values = parameters["belowBand"]["values"]
        band_min = band_values["bandMin"]
        excluded_muscles = set(band_values.get("excludedMuscles", []))
        constraints0 = parameters["belowBand"].get("engineConstraints", {})
        # Fuori dal minimo ma non dal tetto (capOnlyMuscles, P-VOL-FRONT-DELTS): volume vero, come il motore.
        cap_only = set(constraints0.get("capOnlyMuscles", []))
        cede_first = excluded_muscles - cap_only
        constraints = parameters["belowBand"].get("engineConstraints", {})
        trade = constraints.get("emphasisTrade")
        min_sets = budget.get("minSetsPerExercise")

        def timed_role(role):
            # Il ruolo conta nella durata stimata (countsTowardDuration, predefinito vero).
            return role.get("countsTowardDuration", True)

        def available(ex, gym_):
            return set(ex["requires"]) <= set(gym_)

        def without_fallback(pool):
            loaded = {x["pattern"] for x in pool if not x.get("loadFallback")}
            return [x for x in pool if not x.get("loadFallback") or x["pattern"] not in loaded]

        def pick_for(slot):
            # Come il motore: un esercizio loadFallback (piegamenti) solo se lo slot non offre altro
            # dello stesso schema.
            pool = [exercises[c] for c in slot["candidates"] if c in exercises and set(exercises[c]["requires"]) <= set(gym)]
            pool = without_fallback(pool)
            return pool[0] if pool else None

        def add_volume(target, pick, sets):
            target[pick["muscles"]["primary"]] += sets * set_weights["primary"]
            for sec in pick["muscles"]["secondary"]:
                target[sec] += sets * set_weights["secondary"]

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
            if last in EXTENDED_LAST_SETS and pick.get("mechanics") != "isolation":
                return "failure"
            if last == "lengthened_partials" and not pick.get("lengthenedPartials"):
                return "failure"
            return last

        def rest_of(focus, role, pick):
            if focus == "upper_body":
                return role["restSeconds"]["upper"]
            if focus == "legs":
                return role["restSeconds"]["lower"]
            region = patterns[pick["pattern"]]["region"]
            return role["restSeconds"]["upper" if region == "upper" else "lower"]

        def reps_of(it):
            role = pr["roles"][it["slot"]["role"]]
            reps = it["slot"].get("repsOverride", role["reps"])
            ceiling, floor = it["pick"].get("repsCeiling"), it["pick"].get("repsFloor")
            if ceiling and reps["max"] > ceiling["max"]:
                return ceiling
            if floor and reps["min"] < floor["min"]:
                return floor
            return reps

        # Una seduta è una lista di blocchi {"type", "items": [{"slot", "pick", "sets", ...}]}, come
        # i ChosenBlock del motore.
        def minutes_of(focus, blocks):
            # Come sessionMinutes del motore (P-TIME-ESTIMATE): per esercizio con perExercise, piatta
            # con minutesPerSet.
            seconds, flat, extra = 0, 0, 0
            seen = set()
            for b in blocks:
                rounds = 0
                for it in b["items"]:
                    role = pr["roles"][it["slot"]["role"]]
                    pick = it["pick"]
                    first = pick["pattern"] not in seen
                    seen.add(pick["pattern"])
                    mode = role.get("warmup", False)
                    warm = mode is True or (mode == "firstCompoundOfPattern" and first and pick["mechanics"] == "compound")
                    # Il primo multiarticolare della seduta si scalda sempre (P-WARMUP-FIRST-COMPOUND).
                    if pick["mechanics"] == "compound" and "" not in seen:
                        seen.add("")
                        warm = True
                    if not timed_role(role):
                        continue
                    lst = last_set_of(it["slot"], pick)
                    extra += technique_minutes.get(lst, 0) if lst else 0
                    if model is None:
                        flat += it["sets"]
                        continue
                    rp = reps_of(it)
                    rep_seconds = model.get("repSeconds", 0) * (rp["min"] + rp["max"]) // 2
                    # Un lato alla volta: le ripetizioni si fanno due volte (perSide, P-TIME-ESTIMATE).
                    execution = model["setSeconds"] + rep_seconds * (2 if pick.get("perSide") else 1)
                    seconds += it["sets"] * execution + model["changeoverSeconds"]
                    if warm:
                        seconds += model["warmupSeconds"]
                    if b["type"] == "superset":
                        rounds = max(rounds, it["sets"])
                    else:
                        seconds += it["sets"] * rest_of(focus, role, pick)
                if model is not None and b["type"] == "superset":
                    # Come supersetRestFor del motore: una coppia di soli secondary ha il suo recupero.
                    compound = pr.get("compoundSupersetRestSeconds")
                    only_secondary = b["items"] and all(it["slot"]["role"] == "secondary" for it in b["items"])
                    seconds += rounds * (compound if compound is not None and only_secondary else pr["supersetRestSeconds"])
            if model is None:
                return flat * budget["minutesPerSet"] + extra
            return -(-seconds // 60) + extra

        def is_optional_block(b):
            return b["items"] and all(pr["roles"][it["slot"]["role"]].get("optional") for it in b["items"])

        def before_tail(blocks, extra_blocks, drop_tail=False):
            cut = len(blocks)
            while cut > 0 and is_optional_block(blocks[cut - 1]):
                cut -= 1
            return blocks[:cut] + extra_blocks + ([] if drop_tail else blocks[cut:])

        def with_extension(blocks, block, compound):
            # Come insertExtensions: un multiarticolare prima del primo blocco con un ruolo che non lo è.
            if not compound:
                return before_tail(blocks, [block])
            cut = next((i for i, b in enumerate(blocks) if any(it["slot"]["role"] not in ("main", "secondary") for it in b["items"])), None)
            if cut is None:
                cut = len(before_tail(blocks, []))
            return blocks[:cut] + [block] + blocks[cut:]

        def item(slot, pick, **kw):
            return dict(slot=slot, pick=pick, sets=pr["roles"][slot["role"]]["sets"], **kw)

        sessions_state: dict[str, list] = {}
        focus_of = {sess["id"]: sess["focus"] for sess in t["sessions"]}
        removal_rank = {"core": 0, "accessory": 1, "secondary": 2}
        for sess in t["sessions"]:
            blocks = []
            for block in sess["blocks"]:
                items = []
                for slot in [for_goal(x, profile["goal"]) for x in block["slots"]]:
                    pick = pick_for(slot)
                    if not pick:
                        r.error(where, f"{sess['id']}: nessun esercizio disponibile per lo slot {slot['pattern']}")
                        continue
                    items.append(item(slot, pick))
                if items:
                    blocks.append({"type": block["type"], "items": items})
            # Superset delle sedute corte (sessionLayout del motore, P-SUPERSET-SHORT).
            short = t.get("shortSupersets")
            if short and max_minutes <= short["upToDurationMin"]:
                for pair in short["pairs"]:
                    if pair["session"] != sess["id"]:
                        continue
                    have = set(profile["gym"]["equipment"])
                    if pair.get("ifEquipment") and not have & set(pair["ifEquipment"]) or have & set(pair.get("unlessEquipment", [])):
                        continue
                    def find(pattern):
                        return next((i for i, b in enumerate(blocks) if b["type"] == "single" and len(b["items"]) == 1
                                     and b["items"][0]["slot"]["pattern"] == pattern), None)
                    a, b = find(pair["patterns"][0]), find(pair["patterns"][1])
                    if a is None or b is None:
                        continue
                    lo, hi = min(a, b), max(a, b)
                    if profile["goal"] == "strength" and any(blocks[x]["items"][0]["slot"]["role"] == "main" for x in (lo, hi)):
                        continue
                    blocks[lo] = {"type": "superset", "items": blocks[lo]["items"] + blocks[hi]["items"]}
                    blocks.pop(hi)
            sessions_state[sess["id"]] = blocks

        def all_items(sid):
            return [it for b in sessions_state[sid] for it in b["items"]]

        # Taglio per la durata (fitToDuration del motore, P-TIME-TRIM): tra gli slot non principali delle
        # sedute troppo lunghe, quello del muscolo primario con più serie frazionarie nella settimana (fuori
        # dalla fascia per primi), poi per ruolo, poi l'ultimo; una serie in meno fino al minimo, poi via.
        stuck: set = set()
        back_off = pr.get("backOffSets")

        def is_back_off(it):
            # isBackOffLift del motore: un pattern di patterns, o un ruolo di roles con un multiarticolare pesante.
            if not back_off:
                return False
            return it["slot"]["pattern"] in back_off.get("patterns", []) or (
                bool(it["pick"].get("heavyCompound")) and it["slot"]["role"] in back_off["roles"])

        def trim():
            while True:
                over = [sid for sid, bl in sessions_state.items() if sid not in stuck and minutes_of(focus_of[sid], bl) > max_minutes]
                if not over:
                    break
                vol = {k: 0.0 for k in muscles}
                for bl in sessions_state.values():
                    for b in bl:
                        for it in b["items"]:
                            add_volume(vol, it["pick"], it["sets"])
                protected = set(constraints.get("trimProtectedMuscles", []))
                smallest = max([v for m, v in vol.items() if m not in protected and m not in excluded_muscles] + [0])
                share_t = pr.get("heavySetShare")
                best, key = None, None
                for sid in over:
                    supersets = sum(1 for b in sessions_state[sid] if b["type"] == "superset")
                    for bi, b in enumerate(sessions_state[sid]):
                        for ii, it in enumerate(b["items"]):
                            rank = removal_rank.get(it["slot"]["role"])
                            if rank is None or not timed_role(pr["roles"][it["slot"]["role"]]) or it.get("guaranteed"):
                                continue
                            m = it["pick"]["muscles"]["primary"]
                            v = float("inf") if m in cede_first else vol[m]
                            # Come il motore: un'alzata di back-off (P-STRENGTH-BACKOFF) perde serie ma non esce.
                            if is_back_off(it) and (min_sets is None or it["sets"] <= min_sets):
                                continue
                            # Come il motore: un muscolo grande non scende sotto i piccoli, l'ultimo superset non
                            # perde esercizi, con la forza il lavoro moderato cede prima.
                            prot_ok = m not in protected or v - set_weights["primary"] >= smallest - 1e-9
                            can_reduce = min_sets is not None and it["sets"] > min_sets
                            ss_ok = b["type"] != "superset" or supersets > 1 or len(b["items"]) > 2 or can_reduce
                            tier = (0 if prot_ok and ss_ok else 2 if ss_ok else 4 if prot_ok else 6)
                            if share_t and reps_of(it)["max"] <= share_t["repsMax"]:
                                tier += 1
                            k = (-tier, v, 0 if can_reduce else -1, -rank)
                            if key is None or k >= key:
                                best, key = (sid, bi, ii), k
                if best is None:
                    stuck.update(over)
                    continue
                sid, bi, ii = best
                b = sessions_state[sid][bi]
                it = b["items"][ii]
                if min_sets is not None and it["sets"] > min_sets:
                    it["sets"] -= 1
                    continue
                b["items"].pop(ii)
                if not b["items"]:
                    sessions_state[sid].pop(bi)
                elif b["type"] == "superset" and len(b["items"]) == 1:
                    b["type"] = "single"

        trim()

        share = pr.get("heavySetShare")

        def heavy_counts():
            heavy = total = 0
            for sid in sessions_state:
                for it in all_items(sid):
                    role = pr["roles"][it["slot"]["role"]]
                    if role.get("optional") or not timed_role(role):
                        continue
                    total += it["sets"]
                    if reps_of(it)["max"] <= share["repsMax"]:
                        heavy += it["sets"]
            return heavy, total


        def week_volume():
            vol = {k: 0.0 for k in muscles}
            for sid in sessions_state:
                for it in all_items(sid):
                    add_volume(vol, it["pick"], it["sets"])
            return vol

        # Quota di serie pesanti (balanceHeavyShare del motore, P-STRENGTH-REP-ZONE): una serie in meno
        # agli esercizi moderati non principali, quello del muscolo con più serie, fino al minimo.
        while share and min_sets is not None:
            heavy, total = heavy_counts()
            if not total or heavy >= share["minShare"] * total:
                break
            vol = week_volume()
            best, best_v = None, float("-inf")
            for sid in sessions_state:
                for it in all_items(sid):
                    role = pr["roles"][it["slot"]["role"]]
                    if it["slot"]["role"] == "main" or role.get("optional") or not timed_role(role):
                        continue
                    if reps_of(it)["max"] <= share["repsMax"] or it["sets"] <= min_sets:
                        continue
                    v = vol[it["pick"]["muscles"]["primary"]]
                    if v >= best_v:
                        best, best_v = it, v
            if best is None:
                break
            best["sets"] -= 1

        # Serie di back-off (addBackOffSets del motore, P-STRENGTH-BACKOFF): una serie alla volta all'alzata
        # principale del muscolo con meno serie nella settimana, se la seduta ci sta e nessun muscolo supera
        # il tetto, fino a maxSets.
        if back_off:
            bo_cap = constraints.get("bandMaxByExperience", {}).get(profile.get("experience"), band_values["bandMax"])
            blocked = set()
            while True:
                vol = week_volume()
                cands = [(vol[it["pick"]["muscles"]["primary"]], sid, it) for sid in sessions_state for it in all_items(sid)
                         if is_back_off(it) and it["sets"] < back_off["maxSets"] and id(it) not in blocked]
                if not cands:
                    break
                low = min(c[0] for c in cands)
                _, sid, it = next(c for c in cands if c[0] == low)
                it["sets"] += 1
                trial_b = dict(vol)
                add_volume(trial_b, it["pick"], 1)
                over_cap = any(trial_b[m] > bo_cap for m in [it["pick"]["muscles"]["primary"], *it["pick"]["muscles"]["secondary"]])
                if over_cap or minutes_of(focus_of[sid], sessions_state[sid]) > max_minutes:
                    it["sets"] -= 1
                    blocked.add(id(it))

        min_by_muscle = constraints.get("bandMinByMuscle", {})

        def guaranteed(ext):
            f = ext.get("fillToMinimum")
            return f is not None and max_minutes >= f["fromDurationMin"]

        # Estensioni garantite (fillToMinimum del motore, P-SIDE-DELTS-FLOOR), prima delle altre e col
        # primo candidato disponibile: entrano se il muscolo è sotto il suo minimo o mancano esercizi del
        # pattern con le serie dichiarate; il taglio (che non le tocca) fa loro posto; se non basta, no.
        fill_cap = constraints.get("bandMaxByExperience", {}).get(profile.get("experience"), band_values["bandMax"])
        for ext in t.get("extensions", []):
            if not guaranteed(ext):
                continue
            sid, slot, f = ext["session"], ext["slot"], ext["fillToMinimum"]
            role = pr["roles"].get(slot["role"])
            if not role or sid not in sessions_state:
                continue
            ids = {it["pick"]["id"] for it in all_items(sid)}
            patterns_in = {p for it in all_items(sid) for p in (it["slot"]["pattern"], it["pick"]["pattern"])}
            if slot["pattern"] in patterns_in and not ext.get("allowRepeatPattern"):
                continue
            equipped = [exercises[c] for c in slot["candidates"] if c in exercises and available(exercises[c], gym)]
            equipped = without_fallback(equipped)
            pool = [x for x in equipped if x["id"] not in ids and not alike(x["id"], ids)]
            if not pool:
                continue
            used = {it["pick"]["id"] for s2 in sessions_state for it in all_items(s2)}
            pick = next((x for x in pool if x["id"] not in used), pool[0])
            max_sets = f.get("sets", role["sets"])
            full = sum(1 for s2 in sessions_state for it in all_items(s2) if it["pick"]["pattern"] == slot["pattern"] and it["sets"] >= max_sets)
            prim = pick["muscles"]["primary"]
            vol = week_volume()
            floor_m = min_by_muscle.get(prim, band_min)
            below = vol[prim] + 1e-9 < floor_m
            few = full < f.get("minSessions", 0)
            if not below and not few:
                continue
            missing = math.ceil((floor_m - vol[prim]) / set_weights["primary"] - 1e-9) if below else 0
            floor_sets = min(min_sets if min_sets is not None else max_sets, max_sets)
            sets = max_sets if few or missing >= max_sets else (floor_sets if missing <= floor_sets else missing)
            trial_v = dict(vol)
            add_volume(trial_v, pick, sets)
            if any(trial_v[m] > fill_cap for m in [prim, *pick["muscles"]["secondary"]]):
                continue
            if share and reps_of(dict(slot=slot, pick=pick))["max"] > share["repsMax"]:
                heavy, total = heavy_counts()
                if heavy < share["minShare"] * (total + sets):
                    continue
            saved_all = {k: [{"type": b["type"], "items": [dict(it) for it in b["items"]]} for b in bl] for k, bl in sessions_state.items()}
            new_it = dict(slot=slot, pick=pick, sets=sets, guaranteed=True)
            sessions_state[sid] = with_extension(sessions_state[sid], {"type": "single", "items": [new_it]}, slot["role"] in ("main", "secondary"))
            stuck.clear()
            trim()
            if any(minutes_of(focus_of[k], bl) > max_minutes for k, bl in sessions_state.items()):
                sessions_state.clear()
                sessions_state.update(saved_all)

        # Estensioni (P-TIME-EXTEND), come il motore ma col primo candidato disponibile, sul piano senza
        # enfasi: entrano se la seduta resta nel tempo, non ha già il pattern e nessun muscolo
        # dell'esercizio supera il tetto di belowBand.
        cap = band_values["bandMax"]
        cap = constraints.get("bandMaxByExperience", {}).get(profile.get("experience"), cap)
        used_week = {it["pick"]["id"] for sid in sessions_state for it in all_items(sid)}
        for ext in t.get("extensions", []):
            if guaranteed(ext):
                continue
            sid, slot = ext["session"], ext["slot"]
            role = pr["roles"].get(slot["role"])
            if not role or sid not in sessions_state:
                continue
            ids = {it["pick"]["id"] for it in all_items(sid)}
            patterns_in = {p for it in all_items(sid) for p in (it["slot"]["pattern"], it["pick"]["pattern"])}
            if slot["pattern"] in patterns_in and not ext.get("allowRepeatPattern"):
                continue
            equipped = [exercises[c] for c in slot["candidates"] if c in exercises and available(exercises[c], gym)]
            equipped = without_fallback(equipped)
            pool = [x for x in equipped if x["id"] not in ids and not alike(x["id"], ids)]
            if not pool:
                continue
            pick = next((x for x in pool if x["id"] not in used_week), pool[0])
            block = {"type": "single", "items": [item(slot, pick)]}
            arranged = with_extension(sessions_state[sid], block, slot["role"] in ("main", "secondary"))
            if minutes_of(focus_of[sid], arranged) > max_minutes:
                continue
            if share and reps_of(block["items"][0])["max"] > share["repsMax"]:
                saved_ext = sessions_state[sid]
                sessions_state[sid] = arranged
                heavy, total = heavy_counts()
                sessions_state[sid] = saved_ext
                if heavy < share["minShare"] * total:
                    continue
            trial = week_volume()
            add_volume(trial, pick, role["sets"])
            if any(trial[m] > cap for m in [pick["muscles"]["primary"], *pick["muscles"]["secondary"]]):
                continue
            sessions_state[sid] = arranged
            used_week.add(pick["id"])

        # Serie in più ai muscoli ancora sotto il minimo (P-VOL-RAISE), come il motore ma senza superset:
        # serve quando un'estensione non entra perché la seduta ha già un esercizio quasi uguale.
        raise_max = parameters.get("sessionFill", {}).get("values", {}).get("raiseMaxSets", 0)
        raise_by_muscle = parameters.get("sessionFill", {}).get("values", {}).get("raiseMaxSetsByMuscle", {})
        grown = True
        while grown:
            grown = False
            vol = week_volume()
            for sid in sessions_state:
                for it in all_items(sid):
                    prim = it["pick"]["muscles"]["primary"]
                    if pr["roles"][it["slot"]["role"]].get("optional") or prim in excluded_muscles:
                        continue
                    if vol[prim] + 1e-9 >= min_by_muscle.get(prim, band_min) or it["sets"] >= raise_by_muscle.get(prim, raise_max):
                        continue
                    it["sets"] += 1
                    after = week_volume()
                    moved = [prim, *it["pick"]["muscles"]["secondary"]]
                    if minutes_of(focus_of[sid], sessions_state[sid]) > max_minutes or any(after[m] > cap for m in moved):
                        it["sets"] -= 1
                        continue
                    vol, grown = after, True

        # Enfasi, come il motore: dopo le estensioni, in ordine di profilo e di posto. Uno slot entra se la
        # seduta resta nel tempo; altrimenti senza il finisher facoltativo; altrimenti togliendo serie a
        # chi resta nella fascia (P-EMPHASIS-TRADE); altrimenti con il minimo di serie; altrimenti si salta.
        applied: dict[str, list[str]] = {}  # seduta -> esercizi aggiunti per enfasi, in ordine
        allowed: dict[str, list[list[str]]] = {}  # seduta -> candidati di ogni posto riempito
        emphasised = {m for em_id in profile.get("emphasis", []) if em_id in emphases for m in emphases[em_id]["muscles"]}
        base_volume = week_volume()

        def give_one_set(sid, pending):
            if not trade or min_sets is None:
                return False
            def floor_of(m):
                lo = min_by_muscle.get(m, band_min)
                return lo + trade["donorFloorShare"] * (cap - lo)
            protected_e = set(constraints.get("trimProtectedMuscles", []))
            vol = week_volume()
            best, best_margin = None, float("-inf")
            for bi, b in enumerate(sessions_state[sid]):
                for ii, it in enumerate(b["items"]):
                    role = pr["roles"][it["slot"]["role"]]
                    pick = it["pick"]
                    if it["slot"]["role"] == "main" or it.get("emphasis") or it.get("guaranteed") or role.get("optional") or not timed_role(role):
                        continue
                    if pick["muscles"]["primary"] in emphasised:
                        continue
                    give = it["sets"] if it["sets"] - 1 < min_sets else 1
                    if give == it["sets"] and b["type"] == "superset":
                        continue
                    after = dict(vol)
                    add_volume(after, pick, -give)
                    add_volume(after, pending["pick"], pending["sets"])
                    ok = True
                    for m in [pick["muscles"]["primary"], *pick["muscles"]["secondary"]]:
                        if m in excluded_muscles and m not in emphasised:
                            continue
                        limit = base_volume[m] if m in emphasised else (floor_of(m) if m == pick["muscles"]["primary"] else min_by_muscle.get(m, band_min))
                        if after[m] + 1e-9 < limit:
                            ok = False
                    # Un muscolo grande non scende sotto il piccolo che ne ha di più (P-EMPHASIS-TRADE).
                    prim = pick["muscles"]["primary"]
                    if ok and prim in protected_e:
                        small = max([v for m, v in base_volume.items() if m not in protected_e and m not in excluded_muscles and m not in emphasised] + [0])
                        if after[prim] + 1e-9 < small:
                            ok = False
                    if not ok:
                        continue
                    margin = float("inf") if pick["muscles"]["primary"] in cede_first else after[pick["muscles"]["primary"]] - floor_of(pick["muscles"]["primary"])
                    if margin >= best_margin:
                        best, best_margin = (bi, ii), margin
            if best is None:
                return False
            b = sessions_state[sid][best[0]]
            it = b["items"][best[1]]
            if it["sets"] - 1 < min_sets:
                b["items"].pop(best[1])
                if not b["items"]:
                    sessions_state[sid].pop(best[0])
            else:
                it["sets"] -= 1
            return True

        def snapshot(sid):
            return [{"type": b["type"], "items": [dict(it) for it in b["items"]]} for b in sessions_state[sid]]

        for em_id in profile.get("emphasis", []):
            em = emphases.get(em_id)
            if not em:
                r.error(where, f"enfasi senza file '{em_id}'")
                continue
            for pl in em["placements"].get(t["id"], []):
                sid = pl["session"]
                if sid not in sessions_state:
                    continue
                ids = {it["pick"]["id"] for it in all_items(sid)}
                equipped = [exercises[c] for c in pl["slot"]["candidates"] if c in exercises and available(exercises[c], gym)]
                equipped = without_fallback(equipped)
                pick = next((x for x in equipped if x["id"] not in ids and not alike(x["id"], ids)), None)
                if not pick:
                    continue
                new = item(pl["slot"], pick, emphasis=True)
                block = {"type": "single", "items": [new]}
                placed = None
                if minutes_of(focus_of[sid], before_tail(sessions_state[sid], [block])) <= max_minutes:
                    placed = before_tail(sessions_state[sid], [block])
                elif any(not timed_role(pr["roles"][it["slot"]["role"]]) is False and pr["roles"][it["slot"]["role"]].get("optional") for it in all_items(sid)) and \
                        minutes_of(focus_of[sid], before_tail(sessions_state[sid], [block], True)) <= max_minutes:
                    placed = before_tail(sessions_state[sid], [block], True)
                else:
                    saved = snapshot(sid)
                    while give_one_set(sid, new):
                        if minutes_of(focus_of[sid], before_tail(sessions_state[sid], [block])) <= max_minutes:
                            placed = before_tail(sessions_state[sid], [block])
                            break
                    if placed is None and min_sets is not None and min_sets < new["sets"]:
                        reduced = {"type": "single", "items": [dict(new, sets=min_sets)]}
                        if minutes_of(focus_of[sid], before_tail(sessions_state[sid], [reduced])) <= max_minutes:
                            placed = before_tail(sessions_state[sid], [reduced])
                    if placed is None:
                        sessions_state[sid] = saved
                if placed is None:
                    continue
                sessions_state[sid] = placed
                chosen.setdefault(pick["id"], {"role": pl["slot"]["role"], "reps": pr["roles"][pl["slot"]["role"]]["reps"]})
                applied.setdefault(sid, []).append(pick["id"])
                # Un isolamento può ripetere la variante di un'altra seduta (P-ISOLATION-REPEAT): vale
                # ogni esercizio dello stesso schema dei candidati.
                patterns_ok = {x["pattern"] for x in equipped}
                allowed.setdefault(sid, []).append([i for i, x in exercises.items() if x["pattern"] in patterns_ok])

        for sid, blocks in sessions_state.items():
            for it in [x for b in blocks for x in b["items"]]:
                slot, pick = it["slot"], it["pick"]
                reps = slot.get("repsOverride", pr["roles"][slot["role"]]["reps"])
                ceiling = pick.get("repsCeiling")  # P-HINGE-FLOOR, come il motore
                floor = pick.get("repsFloor")  # P-REPS-FLOOR, come il motore
                if ceiling and reps["max"] > ceiling["max"]:
                    reps = ceiling
                elif floor and reps["min"] < floor["min"]:
                    reps = floor
                chosen.setdefault(pick["id"], {"role": slot["role"], "reps": reps})
                add_volume(weekly, pick, it["sets"])
            minutes = minutes_of(focus_of[sid], blocks)
            if minutes > max_minutes:
                r.error(where, f"{sid}: circa {minutes} minuti, oltre i {max_minutes} del profilo")
        want_applied = exp.get("emphasisExercises")
        if want_applied is not None:
            want = {k: list(v) for k, v in want_applied.items()}
            # Quale dei candidati entra dipende dagli esercizi già scelti dal motore (P-VARIANT-FAMILY): qui
            # si controllano le sedute e che l'esercizio sia tra i candidati; l'esatto lo dà l'eval.
            same = {k: len(v) for k, v in applied.items()} == {k: len(v) for k, v in want.items()}
            if not same or any(ex not in ids for k, v in want.items() for ex, ids in zip(v, allowed[k])):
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
