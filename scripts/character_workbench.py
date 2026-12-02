"""Local content editor and release validator. Run with --validate for CI."""
import argparse
import copy
import json
import math
import os
import shutil
import subprocess
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BOOK = ROOT / "data/guild/companions.json"
SKILLS = ROOT / "data/skills/expedition.json"
BANDS = {1: ["F", "E", "D"], 2: ["C", "C", "B"], 3: ["A", "A", "S"], 4: ["SS", "SS", "SSS"]}
MODULES = set("strike heal ward charge drain mark spend burn bleed poison slow expose weaken haste cleanse purge siphon stun".split())
TARGETS = set("nearest far wounded strong pair line marked self ally front rear team".split())
CONDITIONS = set("marked unmarked wounded healthy shielded unshielded energized".split())
TRIGGERS = {"Basic": {"attack"}, "Active": {"cooldown","interval"}, "Ultimate": {"energy"},
            "Reaction": {"opening","low_hp","after_ultimate"}, "Aura": {"opening","interval"}, "Passive": {"opening","low_hp","after_ultimate"}}


def unique_object(items):
    result = {}
    for key, value in items:
        if key in result:
            raise ValueError(f"Duplicate JSON key {key}")
        result[key] = value
    return result


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique_object)


def write(path, value):
    temp = path.with_suffix(".writing")
    temp.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(temp, path)


def validate(book, skills):
    issues, found, coverage, signatures = [], set(), Counter(), {}
    jobs = book["recruitment"]["jobs"]
    owners = {}
    job_weapons = read(ROOT/"data/characters/expedition-balance.json")["job_weapons"]
    native_classes = {"swordsman":"Swordsman","fighter":"Fighter","priest":"Priest","mage":"Mage","archer":"Archer","rogue":"Rogue"}
    if set(book["recruitment"]["class_weights"])!=set(native_classes) or any(v<=0 or not math.isfinite(v) for v in book["recruitment"]["class_weights"].values()):
        issues.append("Invalid class weights")
    for banner in book["recruitment"]["banners"].values():
        if "weights" in banner and (len(banner["weights"])!=9 or sum(banner["weights"])!=10000 or min(banner["weights"])<0):
            issues.append("Invalid rank rates")
    def asset(path):
        return isinstance(path, str) and path.startswith("res://") and (ROOT / path[6:]).is_file()
    for h in book["heroes"]:
        key = h["id"]
        job = jobs.get(h["job_id"], {})
        if key in found or h["class_id"] != job.get("class_id") or h["job_tier"] != job.get("tier") or h["job_branch"] != job.get("branch") or h["rank"] not in BANDS.get(h["job_tier"], []):
            issues.append(f"{key}: invalid identity, class, branch, tier or rank")
        found.add(key)
        if h["recruitment_enabled"]:
            coverage[h["job_id"], h["rank"]] += 1
        if h["job"]!=native_classes.get(h["class_id"]) or h["weapon_type"] not in job_weapons.get(h["job_id"],[]) or not all(math.isfinite(v) and v > 0 for v in [*h["base_stats"].values(),*h["growth_stats"].values(),h["recruitment_weight"]]):
            issues.append(f"{key}: invalid weapon, stats or weight")
        if not all(asset(h[f]) for f in ("portrait_asset","full_art_asset","battle_sprite")):
            issues.append(f"{key}: missing artwork")
        if h["animation_config"] not in ("six_frames","illustrated") or not asset(h.get("vfx_asset","")):
            issues.append(f"{key}: missing animation configuration or VFX")
        if len(h["skills"]) != 4:
            issues.append(f"{key}: expected four skills")
        for slot, sid in enumerate(h["skills"], 1):
            sk = skills.get(sid, {})
            if not sk or sk.get("skill_id") != sid or sk["skill_slot"] != slot or h["job_id"] not in sk["allowed_job_ids"]:
                issues.append(f"{key}: incompatible skill {sid}")
                continue
            if slot < 4 and (sid in owners or sk["owner_character_id"] != key):
                issues.append(f"{key}: shared signature {sid}")
            owners[sid] = key
    for jid, job in jobs.items():
        if not math.isfinite(job["weight"]) or job["weight"] <= 0:
            issues.append(f"{jid}: invalid weight")
        for rank, required in Counter(BANDS[job["tier"]]).items():
            if coverage[jid, rank] < required:
                issues.append(f"{jid}: too few rank {rank}")
    for sid, sk in skills.items():
        slot = sk["skill_slot"]
        valid_type = sk["skill_type"] in (["Basic"] if slot == 1 else ["Active"] if slot == 2 else ["Ultimate"] if slot == 3 else ["Aura","Reaction","Active","Passive"])
        if not valid_type or sk["trigger_event"] not in TRIGGERS.get(sk["skill_type"],set()) or (slot==4 and sk["trigger_event"]=="cooldown"):
            issues.append(f"{sid}: invalid trigger or skill type")
        if not 0 < sk["proc_chance"] <= 1 or not 1 <= sk["hit_count"] <= 5 or min(sk["cooldown"],sk["mana_cost"],sk["initial_cooldown"]) < 0 or sk["mana_cost"]>100:
            issues.append(f"{sid}: invalid timing, hits or cost")
        if sk["animation_id"] not in {"lunge","thrust","sweep","slam","lift","aim","brace","pull"} or sk["sfx_id"] not in {"tap","chord","crest","chime"} or not asset(sk.get("vfx_asset","")):
            issues.append(f"{sid}: missing motion, audio or VFX")
        if not sk["is_enabled"] or not sk["effects"] or not asset(sk["icon_asset"]):
            issues.append(f"{sid}: missing effects or icon")
        for e in sk["effects"]:
            if e["module"] not in MODULES or e["target"] not in TARGETS or e.get("condition","") not in CONDITIONS|{""} or not math.isfinite(e["power"]) or e["power"]<=0 or not 0<e.get("duration",3)<=30 or not 1<=e.get("stack_cap",3)<=8:
                issues.append(f"{sid}: invalid effect")
        if slot<=3:
            signature=tuple((e["module"],e["target"],e.get("condition")) for e in sk["effects"])
            if signature in signatures:
                issues.append(f"{sid}: same effect sequence as {signatures[signature]}")
            signatures[signature]=sid
    return issues


def editor():
    import tkinter as tk
    from tkinter import ttk, messagebox
    book, skills = read(BOOK), read(SKILLS)
    window=tk.Tk()
    window.title("Hắc Ấn Mê Cung · Biên tập nhân vật")
    window.geometry("940x720")
    selected, section = tk.StringVar(), tk.StringVar(value="Hồ sơ")
    saved=[]
    heroes={h["id"]:h for h in book["heroes"]}
    selected.set(next(iter(heroes)))
    bar=ttk.Frame(window)
    bar.pack(fill="x")
    for var, values in [(selected,list(heroes)),(section,["Hồ sơ","Skill 1","Skill 2","Skill 3","Skill 4"])]:
        box=ttk.Combobox(bar,textvariable=var,values=values,state="readonly")
        box.pack(side="left",padx=4,pady=5)
        box.bind("<<ComboboxSelected>>",lambda e: refresh())
    text=tk.Text(window,wrap="word",undo=True)
    text.pack(expand=True,fill="both")
    def refresh():
        hero=heroes[selected.get()]
        obj=hero if section.get()=="Hồ sơ" else skills[hero["skills"][int(section.get()[-1])-1]]
        text.delete("1.0","end")
        text.insert("1.0",json.dumps(obj,ensure_ascii=False,indent=2))
        text.edit_reset()
    def commit():
        try:
            hero=heroes[selected.get()]
            edited=json.loads(text.get("1.0","end"),object_pairs_hook=unique_object)
            newbook,newskills=copy.deepcopy(book),copy.deepcopy(skills)
            newhero=next(h for h in newbook["heroes"] if h["id"]==hero["id"])
            if section.get()=="Hồ sơ":
                if edited["id"]!=hero["id"]: raise ValueError("ID đang dùng trong save.")
                newhero.clear()
                newhero.update(edited)
            else:
                slot=int(section.get()[-1])-1
                sid=hero["skills"][slot]
                if edited["skill_id"]!=sid: raise ValueError("Giữ ID của kỹ năng đang sửa.")
                users=[h for h in book["heroes"] if sid in h["skills"]]
                if len(users)>1:
                    choice=messagebox.askyesnocancel("Kỹ năng dùng chung","Có: áp dụng cho mọi người. Không: tạo bản riêng cho nhân vật này.")
                    if choice is None: return
                    if not choice:
                        sid=hero["id"]+"-personal-4"
                        newhero["skills"][slot]=sid
                        edited.update(skill_id=sid,owner_character_id=hero["id"],allowed_job_ids=[hero["job_id"]])
                newskills[sid]=edited
            errors=validate(newbook,newskills)
            if errors: raise ValueError("\n".join(errors[:15]))
            saved[:]=[(copy.deepcopy(book),copy.deepcopy(skills))]
            persist(newbook,newskills)
        except (KeyError,ValueError,TypeError,OSError) as e:
            messagebox.showerror("Chưa lưu",str(e))
    def persist(b,s):
        write(SKILLS,s)
        try: write(BOOK,b)
        except OSError:
            write(SKILLS,skills)
            raise
        book.clear(); book.update(b)
        skills.clear(); skills.update(s)
        heroes.clear(); heroes.update((h["id"],h) for h in book["heroes"])
        refresh()
    def undo():
        if saved: persist(*saved.pop())
    def preview():
        exe=shutil.which("godot") or os.environ.get("GODOT_BIN")
        if not exe:
            matches=[p for p in ROOT.parent.parent.glob("Godot*_win64.exe") if "console" not in p.name]
            exe=str(matches[0]) if matches else None
        if not exe:
            from tkinter import filedialog
            exe=filedialog.askopenfilename(title="Chọn Godot",filetypes=[("Godot","*.exe")])
        if exe: subprocess.Popen([exe,"--path",str(ROOT),"res://scenes/party/CharacterLab.tscn","--","--hero="+selected.get()],cwd=ROOT)
    ttk.Button(bar,text="Thử bản đã lưu",command=preview).pack(side="left")
    ttk.Button(bar,text="Lưu và kiểm tra",command=commit).pack(side="left")
    ttk.Button(bar,text="Khôi phục lần lưu trước",command=undo).pack(side="left")
    ttk.Button(bar,text="Bỏ bản sửa",command=refresh).pack(side="left")
    refresh()
    window.mainloop()


if __name__=="__main__":
    args=argparse.ArgumentParser()
    args.add_argument("--validate",action="store_true")
    if args.parse_args().validate:
        b,s=read(BOOK),read(SKILLS)
        errors=validate(b,s)
        print(f"{len(b['heroes'])} heroes, {len(b['recruitment']['jobs'])} jobs, {len(s)} skills, {len(errors)} issues")
        for issue in errors: print(issue)
        raise SystemExit(bool(errors))
    editor()
