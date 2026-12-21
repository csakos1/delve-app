"""Regenerate test/fixtures/contract/samples.json with the backend serializers.

Run from a delve-backend checkout with its venv active:
    python ../delve-app/tool/gen_contract_samples.py > ../delve-app/test/fixtures/contract/samples.json
"""
import json, sys, uuid
from datetime import datetime, timedelta, timezone
from delve import API_REVISION, protocol
from delve.attachments import attachment_out
from delve.db.models import Approval, Attachment, Card, Conversation, Message, Run, Schedule, ToolStep, Watch, WatchItem
from delve.serialize import approval_out, card_out, conversation_out, message_out, run_out, step_out
from delve.llama import Props
from delve.system import Parts, switch_out, system_out
from delve.brief import brief_payload
from delve.schedules import schedule_out, schedule_run_out
from delve.stats import RANGES, GpuBucket, RunRow, bucket_edges, edges_between, stats_out
from delve.mirror import mirror_out
from delve.persona import Persona, Section, Topic, persona_out, section_out, topic_out
from pathlib import Path
from delve.watches import item_out, watch_out
from delve.db.models import NewsItem, NewsSource, NewsTopic
from delve import news as nw
from delve.inbox import item_out as inbox_item
from delve.jobs import Job, job_out
from delve.jobs import settings_out as jobs_settings_out
from delve import machine as mc
from delve import timeline as tl
from delve.db.models import TimelineEvent
from delve import alerts as al
from delve.db.models import Alert
from delve.screen import parse_context
from delve.stt import Transcript, stt_out
from delve.speech_text import plan_out
from delve.speech_text import prepare as prepare_speech
from delve import actions as ac
from delve.api.wake import wake_out
from delve.db.models import Note, NoteFolder
from delve.notes import DEFAULT_FOLDER_ID, conflict_title, folder_out, folder_stat_out, note_out
import math

t0 = datetime(2026, 10, 19, 21, 39, 0, 123456, tzinfo=timezone.utc)
conv = Conversation(id="c_5f2a9e1b7c3d4e6f", title="Kernel and CPU count", created_at=t0,
    updated_at=t0 + timedelta(minutes=3), archived=False, last_run_id="run_8e4b1c2d3a4f5e6b",
    thinking=True, context_tokens=8728, context_max=65536, context_measured_at=t0 + timedelta(minutes=3),
    tokens_in=25887, tokens_out=67, tokens_cache_read=17152, origin="app",
    preview="Kernel 7.2.11, 24 CPUs.")
msg = Message(id=412, conversation_id=conv.id, run_id="run_8e4b1c2d3a4f5e6b", role="assistant",
    content="Kernel 7.2.11, 24 CPUs.", interim="I'll check uname and nproc.", reasoning=None,
    client_msg_id=None, status="final", created_at=t0 + timedelta(seconds=2))
screen_ctx = parse_context({"kind": "screen", "app": "Firefox", "package": "org.mozilla.firefox",
    "url": "https://hardverapro.hu/apro/asus_rtx_3060.html", "text": "ASUS Dual RTX 3060 12 GB\n78 000 Ft",
    "truncated": False, "at": "2026-10-19T23:38:40+02:00"})
umsg = Message(id=411, conversation_id=conv.id, run_id="run_8e4b1c2d3a4f5e6b", role="user",
    content="uname -r && nproc", interim=None, reasoning=None,
    client_msg_id=uuid.UUID("0b8f3c52-7a1e-4d2b-9c61-2f5e8a7d3b10"), status="final", created_at=t0,
    context=screen_ctx)
att = Attachment(id=uuid.UUID("5d0c7e2a-41b9-4c8e-9f3a-6b2d1e0f9a87"), kind="image", mime="image/jpeg",
    filename="screen.jpg", size_bytes=64895, sha256="0" * 64, conversation_id=conv.id, message_id=411,
    created_at=t0 - timedelta(seconds=20))
run = Run(run_id="run_8e4b1c2d3a4f5e6b", conversation_id=conv.id, status="completed", thinking=False,
    origin="app", queued_at=t0, started_at=t0 + timedelta(seconds=1), ended_at=t0 + timedelta(seconds=3),
    usage={"input_tokens": 17315, "output_tokens": 63, "cache_read_tokens": 17152},
    perf={"sse_reconnects": 0, "first_delta_s": 2.96, "context_source": "final_read", "llama_calls_seen": 2,
          "prompt_tokens": 122, "predicted_tokens": 63, "prefill_tps": 210.4, "gen_tps": 20.6}, error=None,
    model="Qwen3.8-27B · IQ4_XS")
appr = Approval(request_id="apr_3c9d1e2f", run_id="run_8e4b1c2d3a4f5e6b", conversation_id=conv.id,
    command="rm -r /tmp/delve-12-4-smoke-dir", description="recursive delete", pattern_keys=["rm -r"],
    action_class="delete_kill", status="pending", choice=None, decided_by=None, created_at=t0,
    hermes_deadline=t0 + timedelta(seconds=300), expires_at=t0 + timedelta(minutes=30), responded_at=None)
step = ToolStep(id=97, run_id=run.run_id, tool="terminal", status="ok", preview_start="uname -r && nproc",
    result={"exit_code": 0, "output": "7.2.11-arch1-1\n24"}, result_raw='{"exit_code": 0}',
    user_summary=None, duration_s=0.41, seq_started=5, seq_completed=7, approval_request_id="apr_3c9d1e2f")

card = Card(id="643692effbf845d9b4a0594509b03157", v=1, type="water", severity="info",
    ts=t0 - timedelta(hours=1), origin="script", session_id=None,
    payload={"station": "Siófok", "level_cm": 98.0, "measured_at": "2026-10-19T18:52:00Z",
             "trend_cm_24h": -2.0, "lake_avg_cm": 101.0, "lake_avg_trend_cm_24h": -1.0,
             "data_source": "vizugy.hu"},
    received_at=t0 - timedelta(hours=1) + timedelta(seconds=1))

# B3: the system view (values from delve-infra tests/fixtures/system)
gpus = [
    {"index": 0, "name": "NVIDIA GeForce RTX 4070 SUPER", "temp_c": 51.0, "mem_used_mib": 11381,
     "mem_total_mib": 12282, "util_pct": 6.0, "power_w": 40.39, "power_limit_w": 220.0},
    {"index": 1, "name": "NVIDIA GeForce RTX 3050", "temp_c": 49.0, "mem_used_mib": 6693,
     "mem_total_mib": 8192, "util_pct": 0.0, "power_w": 14.52, "power_limit_w": 130.0},
]
detail = {"status": "degraded", "readiness": {"checks": {
    "disk": {"status": "degraded", "used_percent": 96.4, "free_bytes": 15779127296},
    "gateway": {"status": "ok"}}}}
# M: the model presets as the helper lists them (`llama.models`)
GB = 1000 ** 3
def preset(name, file, ctx=65536, size=None, label=None, note=None, vision=True, thinking="toggle", reason=None):
    return {"name": name, "file": file, "label": label, "note": note, "ctx": ctx, "vision": vision,
            "thinking": thinking, "size_bytes": size, "usable": reason is None, "reason": reason}
presets = {"active": "qwen38-27b-iq4xs", "models": [
    preset("qwen38-27b-iq4xs", "Qwen3.8-27B-UD-IQ4_XS.gguf", size=14252845984),
    preset("qwen38-27b-q6k", "Qwen3.8-27B-UD-Q6_K.gguf", size=int(22.1 * GB), note="Q6 since the RTX 3060"),
    preset("qwen38-27b-abl", "Qwen3.8-27B-abliterated-Q4_K_M.gguf", size=int(16.5 * GB),
           label="Qwen3.8-27B abliterated", vision=False),
    preset("reasoner-32b", "Reasoner-32B-Q4_K_M.gguf", size=int(19.8 * GB), thinking="always"),
    preset("qwen38-9b", "Qwen3.8-9B-Q8_0.gguf", ctx=32768, size=int(9.7 * GB), reason="context_below_64k"),
    preset("test-broken", "does-not-exist.gguf", vision=False, reason="model_missing"),
]}
system_running = system_out(Parts(checked_at=t0, hermes_ok=True, hermes_version="0.22.2",
    hermes_detail=detail, hermes_unit={"active_state": "active", "active_since": 1792535518},
    llama_unit={"active_state": "active", "active_since": 1792537434, "inactive_since": 1792535668},
    llama_healthy=True, props=Props("Qwen3.8-27B", "IQ4_XS", 65536, 1, file="Qwen3.8-27B-UD-IQ4_XS.gguf", vision=True),
    slot_busy=True, gen_tps=21.4, active_runs=1, queued_runs=1, gpus=gpus, presets=presets,
    cpu_temp=54.9, booted_at=int((t0 - timedelta(hours=3, minutes=12)).timestamp())))
system_stopped = system_out(Parts(checked_at=t0, hermes_ok=True, hermes_version="0.22.2",
    hermes_detail=detail, hermes_unit={"active_state": "active", "active_since": 1792535518},
    llama_unit={"active_state": "inactive", "active_since": 1792535325, "inactive_since": 1792535668},
    known_slots=1, intent="stopped", queued_runs=2, presets=presets,
    gpus=[{**gpus[0], "mem_used_mib": 1266}, {**gpus[1], "mem_used_mib": 15}]))

# C1: GET /api/v1/machine - the helper's answers of delve-backend's tests (taken from a real
# desktop): a unit nobody watches has failed, the root file system is nearly full, one disk
# is dead and one has bad sectors - neither holds a mounted file system
helper = json.loads(Path("tests/fixtures/system/helper-responses.json").read_text())
m_units = json.loads(json.dumps(helper["units.status/ok"]))
m_units["scopes"][0]["failed"] = [{"unit": "delve-failtest.service", "sub": "failed",
                                   "description": "/usr/bin/false"}]
m_disks = json.loads(json.dumps(helper["disk.status/ok"]))
m_disks["filesystems"][0].update(used_bytes=932737949696, avail_bytes=62900000000, used_pct=93.7)
m_at = t0.timestamp()
machine_view = mc.machine_out(mc.units_out(m_units, None, m_at - 20),
    mc.disks_out(m_disks, None, m_at - 140), mc.errors_out(helper["journal.errors/ok"], None, m_at - 140))
machine_errors = mc.errors_out(helper["journal.errors/ok"], None, m_at - 140, groups=True)
machine_log = mc.log_out(helper["journal.tail/ok"])
m_sda = next(d for d in machine_view["disks"]["disks"] if d["name"] == "sda")

# C2: GET /api/v1/timeline - three days of the timeline, built with the backend's own row
# builders; the transactions are the helper's answer of delve-backend's tests
def tl_at(days, hour, minute=0):
    return datetime(2026, 10, 19, hour, minute, tzinfo=timezone.utc) - timedelta(days=days)

tl_tx = helper["pacman.log/ok"]["transactions"]
tl_upgrade = tl.packages_entry({**tl_tx[0], "started_at": tl_at(1, 9, 0).timestamp(),
                                "ended_at": tl_at(1, 9, 1).timestamp()})
tl_failed_tx = tl.packages_entry({**tl_tx[2], "started_at": tl_at(2, 15, 30).timestamp(),
                                  "ended_at": tl_at(2, 15, 31).timestamp()})
tl_unit = {"unit": "hermes-gateway.service", "active": "failed", "sub": "failed", "result": "exit-code"}
tl_incident = {"id": "98de85_009110dce5cf", "state": "detected", "job": "98de85fe6a1f", "type": "script",
               "first_seen": "2026-10-19T10:35:16.146881+02:00", "last_seen": "2026-10-19T10:35:16.146881+02:00",
               "error": "Script exited with code 2 stderr: cron_failtest: simulated parse_failed"}
tl_entries = [  # newest first, as the list gives them
    tl.llama_entry("llama_switch_failed", tl_at(0, 15, 12), by="pixel", model="Reasoner 32B · Q5",
                   previous="Qwen3.8-27B · Q6", error="timeout", elapsed_s=180),
    tl.unit_entry("unit_up", tl_at(0, 13, 40), "agent", {**tl_unit, "active": "active", "sub": "running",
                                                         "result": "success"}, down_s=420),
    tl.unit_entry("unit_down", tl_at(0, 13, 33), "agent", tl_unit),
    tl.run_entry(tl_at(0, 11, 5), run.run_id, conv.id, "hermes_unavailable", conversation=conv.title,
                 origin="app"),
    tl.incident_entry(tl_at(0, 8, 36), tl_incident, "detected"),
    tl.start_entry(tl_at(0, 6, 21)),
    tl.boot_entry({"boot_id": "8ea7721c-4790-4a12-a981-b52a87f45566", "booted_at": tl_at(0, 6, 20).timestamp()}),
    tl.missed_entry({"id": "7c1e9d2a-4b3f-4e5a-9c8d-1f2e3a4b5c6d", "name": "Morning brief", "kind": "brief",
                     "next_run_at": tl_at(-1, 5, 30).isoformat()}, tl_at(0, 5, 30)),
    tl.llama_entry("llama_stop", tl_at(1, 20, 2), by="pixel"),
    tl_upgrade,
    tl.unit_entry("unit_failed", tl_at(2, 16, 45), "system",
                  {"unit": "delve-failtest.service", "sub": "failed", "description": "/usr/bin/false"}),
    tl_failed_tx,
]
tl_rows = [TimelineEvent(id=200 - i, at=e.at, kind=e.kind, category=tl.KINDS[e.kind], severity=e.severity,
                         ref=e.ref, title=e.title, subtitle=e.subtitle, detail=e.detail)
           for i, e in enumerate(tl_entries)]
tl_by_kind = {r.kind: r for r in reversed(tl_rows)}
timeline_page = {"data": [tl.event_out(r) for r in tl_rows], "more": True, "updated_at": t0.isoformat()}
timeline_packages_row = tl.event_out(tl_by_kind["packages"], full=True)

# C3: GET /api/v1/alerts - the root file system nearly full (a warning nobody acknowledged),
# a hot GPU that became an alert, a failed unit acknowledged on the phone
def al_row(id, rule, key, severity, target, finding, started, acked=None):
    return Alert(id=id, rule=rule, key=key, severity=severity, state="firing", target=target,
                 title=finding.title, subtitle=finding.subtitle,
                 detail={**finding.detail, "resolved_title": finding.resolved},
                 started_at=started, updated_at=t0, resolved_at=None,
                 notified_at=started, acked_at=acked, acked_by="pixel" if acked else None)

al_facts = al.Facts(
    machine={"disks": {"error": None, "checked_at": "t", "disks": [], "filesystems": [
        {"mount": "/", "source": "/dev/nvme2n1p2", "used_pct": 93.9, "avail_bytes": 60.6e9,
         "reasons": ["space_low"], "btrfs": None}]},
             "units": {"error": None, "checked_at": "t", "scopes": [
        {"scope": "system", "error": None, "watched": [],
         "failed": [{"unit": "delve-failtest.service", "description": "/usr/bin/false"}]}]}},
    system={"gpus": [{"index": 1, "name": "NVIDIA GeForce RTX 3060", "temp_c": 91.0}]})
al_disk = al.disk_space(al_facts, al.Thresholds(), {})[0][0]
al_gpu = al.gpu_hot(al_facts, al.Thresholds(), {})[0][0]
al_unit = al.unit_failed(al_facts, al.Thresholds(), {})[0][0]
al_rows = [
    al_row(7, "gpu_hot", al_gpu.key, "alert", "system", al_gpu, t0 - timedelta(minutes=6)),
    al_row(3, "disk_space", al_disk.key, "warn", "machine", al_disk, t0 - timedelta(hours=10)),
    al_row(6, "unit_failed", al_unit.key, "warn", "machine", al_unit, t0 - timedelta(minutes=40),
           acked=t0 - timedelta(minutes=30)),
]
alerts_list = {"data": [al.alert_out(r) for r in al_rows], "firing": 3, "unacked": 2,
               "severity": "alert", "updated_at": t0.isoformat()}
al_resolved = al.resolved_entry(al_rows[1], t0)

# C4: GET /api/v1/actions - the cache cleaned from the phone, a reboot asked the evening
# before, Hermes restarted once and failed once; the boot report of the morning
ac_cache_at = t0 - timedelta(minutes=12)
ac_cache = ac.last_out(ac_cache_at, "pixel", "ok",
                       detail={"removed": 143, "bytes": 2265595166, "left": 0})
ac_cache_entry = ac.action_entry("pacman_cache", ac_cache_at, "pixel", "ok",
                                 detail={"removed": 143, "bytes": 2265595166, "left": 0})
ac_lasts = {
    "hermes_restart": ac.last_out(t0 - timedelta(days=2), "pixel", "failed",
                                  error="Failed to restart hermes-gateway.service: Transport endpoint is not connected"),
    "smart_refresh": ac.last_out(t0 - timedelta(hours=3), "pixel", "ok",
                                 detail={"smart_at": (t0 - timedelta(hours=3) + timedelta(seconds=40)).isoformat()}),
    "pacman_cache": ac_cache,
    "water_level": ac.last_out(t0 - timedelta(hours=5), "pixel", "started", detail={"job": "balaton-water"}),
    "reboot": ac.last_out(t0 - timedelta(hours=14), "pixel", "ok",
                          detail={"in_s": 10, "already": False, "boot_id": "5d8c1f0a-2b3e-4c7d-9e6f-0a1b2c3d4e5f",
                                  "stopped_run": None}),
}
ac_list = {"data": [ac.action_out(n, ac_lasts.get(n), running=False) for n in ac.NAMES],
           "runs": {"active": 1, "queued": 0}, "jobs": 2, "updated_at": t0.isoformat()}
ac_preview = {"packages": 143, "bytes": 2265595166, "keep": 2, "busy": False}
ac_booted = t0 - timedelta(hours=14) + timedelta(seconds=40)
ac_boot = ac.boot_report_entry(ac_booted + timedelta(seconds=150), "8ea7721c-4790-4a12-a981-b52a87f45566",
                               ac_booted, llama_s=72.0, llama_wanted=True, hermes_s=102.0,
                               failed=["lcd-screen.service"], asked_by="pixel",
                               asked_at=t0 - timedelta(hours=14), waited_s=95)

# B4: schedules and the morning brief
brief_sched = Schedule(id=uuid.UUID("7c1e9d2a-4b3f-4e5a-9c8d-1f2e3a4b5c6d"), kind="brief",
    name="Morning brief", cron="30 7 * * *", prompt=None, conversation_mode="new",
    conversation_id=None, thinking=False, enabled=True, next_run_at=t0 + timedelta(hours=8),
    last_run_at=t0 - timedelta(hours=16), last_status="ok", last_error=None,
    created_at=t0 - timedelta(days=2), updated_at=t0 - timedelta(hours=16))
prompt_sched = Schedule(id=uuid.UUID("2b4d6f8a-1c3e-4a5b-8d7f-9e0a1b2c3d4e"), kind="prompt",
    name="Arch news digest", cron="52 8,12,20 * * *", prompt="Summarize today's Arch news in three lines.",
    conversation_mode="fixed", conversation_id=conv.id, thinking=False, enabled=True,
    next_run_at=t0 + timedelta(hours=11), last_run_at=t0 - timedelta(minutes=47), last_status=None,
    last_error=None, created_at=t0 - timedelta(days=1), updated_at=t0 - timedelta(minutes=47))
updates_card = Card(id="5d0c9b8a7f6e4d3c2b1a0f9e8d7c6b5a", v=1, type="updates", severity="info",
    ts=t0 - timedelta(hours=2), origin="script", payload={"count": 44, "packages": ["clang"],
    "checked_at": "2026-10-19T19:39:00Z"}, received_at=t0 - timedelta(hours=2))
brief = brief_payload(now=t0, host={"uptime_s": 275400, "booted_at": 1792443359},
    incidents=[{"id": "98de85_009110dce5cf", "state": "detected", "job": "98de85fe6a1f",
                "error": "Script exited with code 2 stderr: cron_failtest: simulated parse_failed",
                "last_seen": "2026-10-19T21:35:16.146881+02:00"}],
    updates=updates_card, water=card, system=system_running, machine=machine_view,
    alerts={"firing": 3, "items": [{"rule": r.rule, "severity": r.severity, "title": r.title}
                                   for r in al_rows]})
brief_card = Card(id="3e69fb78e25c4d45bfdbe18b3e3da170", v=1, type="brief", severity="warn",
    ts=t0, origin="backend", session_id=None, payload=brief, received_at=t0)

# B5: GET /api/v1/stats?range=24h, a day in the shape of design 15 (deterministic)
spec = RANGES["24h"]
hours = bucket_edges(t0, spec.bucket, spec.count)
stat_runs = []
for h in range(24):
    if h % 4 == 3:
        continue  # an idle hour: gaps in the speed lines
    end = hours[h] + timedelta(minutes=40)
    if end > t0:
        end = t0 - timedelta(minutes=5)
    wait = 2 if h in (9, 12, 23) else 0
    stat_runs.append(RunRow(status="completed", queued_at=end - timedelta(minutes=2 + wait),
        started_at=end - timedelta(minutes=2), ended_at=end,
        usage={"input_tokens": 12000 + 400 * h, "output_tokens": 300, "total_tokens": 12300 + 400 * h,
               "cache_read_tokens": int((12000 + 400 * h) * (0.72 + 0.005 * h))},
        perf={"gen_tps": round(21.4 + 0.6 * math.sin(h / 2), 1),
              "prefill_tps": round(640 + 30 * math.sin(h / 3), 1), "prompt_tokens": 900}))
stat_lat = [(hours[h] + timedelta(minutes=30), s) for h, s in ((8, 30.0), (11, 12.0), (12, 95.0), (17, 25.0), (22, 118.0))]
fine = edges_between(hours[0], hours[-1], spec.gpu_bucket)
stat_gpus = [
    GpuBucket(index=0, name="NVIDIA GeForce RTX 4070 SUPER",
              temp=[round(45 + 26 * max(0.0, math.sin(i / 14)), 1) for i in range(len(fine) - 1)],
              power=[round(20 + 167 * max(0.0, math.sin(i / 14)), 1) for i in range(len(fine) - 1)],
              last_temp=71.0, last_power=187.0),
    GpuBucket(index=1, name="NVIDIA GeForce RTX 3050",
              temp=[None] * 6 + [round(40 + 18 * max(0.0, math.sin(i / 14)), 1) for i in range(6, len(fine) - 1)],
              power=[None] * 6 + [round(8 + 54 * max(0.0, math.sin(i / 14)), 1) for i in range(6, len(fine) - 1)],
              last_temp=58.0, last_power=62.0),
]
stats_day = stats_out(range_key="24h", now=t0, runs=stat_runs, latencies=stat_lat, queued_now=2,
    gpus=stat_gpus, gpu_edges=fine,
    sampling={"interval_s": 60, "ok": True, "error": None, "last_at": (t0 - timedelta(seconds=20)).isoformat()})

# W2/W3: a watch with its counters, a judged hit and a reserved one
watch = Watch(slug="rtx-4070-super-180k", name="RTX 4070 Super ≤180k", source="hardverapro",
    url="https://hardverapro.hu/aprok/hardver/videokartya/keres.php?stext=rtx+4070+super",
    criteria="Semmi nem utal rá, hogy a videokártyát bányászásra használták.",
    filters={"include": ["4070 super"], "any": [], "exclude": ["bánya"], "min_price": None,
             "max_price": 180000, "fetch_details": True, "notify_existing": False},
    stop_after_hit=False, schedule="15 8,13,19 * * *", def_hash="0" * 16, defined_at=t0 - timedelta(days=1),
    job_id="12abb4a038c0", job_state="scheduled", next_run_at=t0 + timedelta(hours=1),
    last_check_at=t0 - timedelta(minutes=20), last_status="ok", last_error_code=None, last_error=None,
    last_items=27, last_matched=1, errors_in_row=0, stopped_at=None,
    created_at=t0 - timedelta(days=1), updated_at=t0 - timedelta(minutes=20), deleted_at=None)
watch_counts = {"hits": 3, "hits_24h": 2, "pending": 1, "rejected": 2, "last_hit_at": t0 - timedelta(minutes=20)}
hit = WatchItem(id=17, slug=watch.slug, item_id="ha:8231467", card_id="a" * 32,
    title="Gigabyte RTX 4070 Super Gaming OC 12G – garanciális",
    url="https://hardverapro.hu/apro/gigabyte_rtx_4070_super_gaming_oc/friss.html", price="165 000 Ft",
    price_value=165000, location="Budapest XI.", posted="ma 13:02", excerpt="Garanciális, számlával.",
    reserved=False, verdict="match", reason="Nem említ bányászást; garanciális, számlával.", notify=True,
    attempts=1, seen_at=t0 - timedelta(minutes=20), judged_at=t0 - timedelta(minutes=19),
    notified_at=t0 - timedelta(minutes=19), available_at=None)

persona = Persona(
    sections=(
        Section("Basics", "- Name: Minta Bence. Lives in Győr.\n- Dog: Zsömle, a vizsla."),
        Section("Answering", "- Writes Hungarian, often without accents. Answer briefly.", True),
        Section("His own words", '- "a torony" = the desktop; "a kicsi" = the laptop.'),
    ),
    topics=(
        Topic("books", "Books", "what he reads", "- Scandinavian crime.", True),
        Topic("gepek", "Machines", "parts, disks and the home network", "- The desktop: 48 GB RAM."),
    ),
    available=True,
)
# N2: News (an invented reader; a merged sailing story with its text, a day of releases)
n_topic = NewsTopic(id="sailing", name="Sailing", description="America's Cup, SailGP, the Balaton.",
    position=0, enabled=True)
n_source = NewsSource(id="sail-world.com", topic_id="sailing", url="https://www.sail-world.com/rss",
    kind="feed", window_h=48, every_min=60, enabled=True, origin="import", last_at=t0,
    last_ok_at=t0, last_status="error", last_http=503, last_error_code="http_503",
    last_error="Service Unavailable", last_items=0, last_new=0, errors_in_row=3)
n_story = NewsItem(id=8121, key="0" * 32, source_id="sail-world.com", topic_id="sailing", kind="feed",
    title="Team USA launches its new AC75 ahead of the Naples regatta",
    url="https://www.sail-world.com/news/290112", publisher="Sail-World",
    excerpt="The American challenger rolled out its second boat in Naples.",
    published_at=t0 - timedelta(hours=2), seen_at=t0 - timedelta(hours=1, minutes=40), gn=False,
    releases=None, score=9, why="Vízre tette új AC75-ösét a Team USA Nápoly előtt.", setup=False,
    summary_hu="A Team USA vízre tette második AC75-ösét Nápolyban. A hajó két hét tesztelés után indul az előregattán.",
    text="The American challenger rolled out its second boat on Tuesday.\n\nTesting starts next week.",
    text_state="ok", text_error=None, text_url="https://www.sail-world.com/news/290112",
    text_at=t0 - timedelta(hours=1), read_at=None, saved_at=t0 - timedelta(minutes=30), feedback="more")
n_other = NewsItem(id=8133, publisher="Scuttlebutt", title="Team USA splashes AC75 number two",
    url="https://www.sailingscuttlebutt.com/2026/10/19/team-usa", published_at=t0 - timedelta(hours=1))
n_release = NewsItem(id=8140, key="1" * 32, source_id="llama-cpp", topic_id="local_ai", kind="release",
    title="llama.cpp - 2 releases (b11690 ... b11712)", url="https://github.com/ggml-org/llama.cpp/releases",
    publisher="llama.cpp", excerpt=None, published_at=t0, seen_at=t0, gn=False,
    releases=[{"tag": "b11712", "url": "https://github.com/ggml-org/llama.cpp/releases/tag/b11712",
               "published_at": t0.isoformat()},
              {"tag": "b11690", "url": "https://github.com/ggml-org/llama.cpp/releases/tag/b11690",
               "published_at": (t0 - timedelta(hours=5)).isoformat()}],
    score=6, why="Új llama.cpp kiadások a géped inference-szerveréhez.", setup=True, summary_hu=None,
    text_state=None, text_url=None, read_at=None, saved_at=None, feedback=None)
n_item = nw.item_out(n_story, 2)
n_rel = nw.item_out(n_release)
n_story_out = {**n_item, "others": [nw.other_out(n_other)], "text": n_story.text,
    "text_at": n_story.text_at.isoformat(), "text_now": False, "text_error": None}
# I0: GET /api/v1/inbox - one item of every kind (the approval waits), a hit cleared today
missed_sched = Schedule(id=uuid.UUID("9a3c5e7b-2d4f-4b6a-8c1e-0f2a4b6c8d1e"), kind="prompt",
    name="Weekly disk report", cron="0 9 * * 1", prompt="Report the disk usage of / and /home.",
    conversation_mode="new", conversation_id=None, thinking=False, enabled=True,
    next_run_at=t0 + timedelta(days=6), last_run_at=t0 - timedelta(days=7), last_status="failed",
    last_error="missed", created_at=t0 - timedelta(days=30), updated_at=t0 - timedelta(hours=12))
cleared_hit = WatchItem(id=12, slug=watch.slug, item_id="ha:8229914", card_id="b" * 32,
    title="ASUS Dual RTX 4070 Super EVO OC", url="https://hardverapro.hu/apro/asus_dual_rtx_4070_super/friss.html",
    price="172 000 Ft", price_value=172000, location="Győr", posted="tegnap 18:40", excerpt=None,
    reserved=False, verdict="match", reason="Garanciás, bányászatra nem utal semmi.", notify=True,
    attempts=1, seen_at=t0 - timedelta(hours=27), judged_at=t0 - timedelta(hours=27),
    notified_at=t0 - timedelta(hours=27), available_at=None)
failed_switch = switch_out("failed", src="qwen38-27b-iq4xs", to="reasoner-32b", by="Pixel 9 Pro XL",
    at=(t0 - timedelta(minutes=2)).isoformat(), error="exited", elapsed_s=34)
in_approval = inbox_item("approval", appr.request_id, appr.created_at, title=appr.command,
    source=conv.title, approval=approval_out(appr))
in_hit = inbox_item("watch_hit", hit.id, hit.judged_at, title=hit.title, source=watch.name,
    hit=item_out(hit))
in_story = inbox_item("must_read", n_story.id, n_story.seen_at, title=n_story.title,
    source=n_story.publisher, story=nw.item_out(n_story))
in_feed = inbox_item("feed_failing", n_source.id, t0 - timedelta(minutes=25), title=n_source.url,
    source=n_topic.name, feed=nw.source_out(n_source))
in_switch = inbox_item("switch_failed", "llama", t0 - timedelta(minutes=2), title=failed_switch["to"],
    source=failed_switch["from"], switch=failed_switch)
in_schedule = inbox_item("schedule_failed", missed_sched.id, missed_sched.updated_at,
    title=missed_sched.name, source=missed_sched.last_error, schedule=schedule_out(missed_sched))
in_cleared = inbox_item("watch_hit", cleared_hit.id, cleared_hit.judged_at, title=cleared_hit.title,
    source=watch.name, hit=item_out(cleared_hit))
# T6: GET /api/v1/jobs - a command in a tab of the app, one in a terminal of the desktop
# that reports its progress
job = Job(id="482350-1795819180-1", command="flutter test", session="delve-1", window="0",
    terminal="tmux", tty="pts/3", cwd="~/delve-app", started=(t0 - timedelta(seconds=75)).timestamp(),
    seen=t0.timestamp())
job_progress = Job(id="51233-1795819300-4", command="./qbench.sh --models all", session=None,
    window=None, terminal="kitty", tty="pts/8", cwd="~/bench",
    started=(t0 - timedelta(minutes=40)).timestamp(), seen=t0.timestamp(), done=37.0, total=120.0,
    note="qwen38 q6", progress_at=(t0 - timedelta(seconds=5)).timestamp(), first_done=1.0,
    first_at=(t0 - timedelta(minutes=39)).timestamp())
# J1 (API 35): notes - the default folder (renamed nowhere), a checklist folder, a note with
# items the agent changed last, a task, one in the Trash, a conflict copy (invented content)
nf_default = NoteFolder(id=DEFAULT_FOLDER_ID, name="Notes", kind="notes", position=0, is_default=True,
    rev=1, seq=1, updated_at=datetime(2000, 1, 1, tzinfo=timezone.utc), updated_by="", deleted_at=None)
nf_shop = NoteFolder(id=uuid.UUID("0193b5a0-7c2e-7d41-9e8a-3f6b2c1d4e5f"), name="Shopping", kind="checklist",
    position=1, is_default=False, rev=2, seq=4, updated_at=t0 - timedelta(days=1), updated_by="pixel",
    deleted_at=None)
note_boat = Note(id=uuid.UUID("0193b5a1-2b3c-7d4e-8f50-61728394a5b6"), folder_id=DEFAULT_FOLDER_ID,
    title="Boat - winter jobs", body="- [ ] check the sails\n- [x] engine service\nThe trapeze line is worn.",
    done=False, pinned=True, position=0, rev=3, body_rev=2, seq=7, created_at=t0 - timedelta(days=3),
    updated_at=t0 - timedelta(minutes=20), updated_by="agent", trashed_at=None, purged=False)
note_milk = Note(id=uuid.UUID("0193b5a2-3c4d-7e5f-9a61-728394a5b6c7"), folder_id=nf_shop.id, title="",
    body="milk", done=True, pinned=False, position=0, rev=2, body_rev=1, seq=6,
    created_at=t0 - timedelta(hours=5), updated_at=t0 - timedelta(hours=1), updated_by="pixel",
    trashed_at=None, purged=False)
note_old = Note(id=uuid.UUID("0193b5a3-4d5e-7f60-8b72-8394a5b6c7d8"), folder_id=DEFAULT_FOLDER_ID,
    title="Old list", body="- [ ] nothing", done=False, pinned=False, position=0, rev=2, body_rev=1, seq=5,
    created_at=t0 - timedelta(days=9), updated_at=t0 - timedelta(days=2), updated_by="pixel",
    trashed_at=t0 - timedelta(days=2), purged=False)
note_copy = Note(id=uuid.UUID("0193b5a4-5e6f-7071-9c83-94a5b6c7d8e9"), folder_id=DEFAULT_FOLDER_ID,
    title=conflict_title("Boat - winter jobs", "", "pixel", t0), body="- [ ] check the sails\n- [ ] varnish",
    done=False, pinned=False, position=0, rev=1, body_rev=1, seq=9, created_at=t0, updated_at=t0,
    updated_by="pixel", trashed_at=None, purged=False)

# PR1 / AT1 (API 36 - 39): projects and handoffs
from delve.db.models import Handoff, Project, ProjectFile, ProjectMemory
from delve.handoffs import handoff_out
from delve.handoffs import text as hx
from delve.projects.core import file_out, memory_out, project_out
from delve.projects.block import general_context
pj = Project(id=uuid.UUID("0193c0a0-1111-7a00-8000-000000000001"), name="Delve",
    description="Mobil + desktop app a lokális agenthez", icon=None, color=None,
    instructions="Válaszolj tömören, a parancsokat bash blokkban add.", instructions_cloud=True,
    default_kind="agent", default_preset="qwen4-35b-a3b-q6-256k", default_general_model=None,
    local_only=False, auto_accept_handoffs=False, notes_folder_id=nf_shop.id, machine_path="~/delve-app",
    position=0, memory_no=15, next_decision_no=2804, next_open_no=1202, archived_at=None,
    created_at=t0 - timedelta(days=9), updated_at=t0 - timedelta(minutes=5))
pj_counts = {"chats": 12, "memory": 14, "proposals": 3, "files": 8, "bytes": 3565158,
    "last_active_at": t0 - timedelta(minutes=4)}
pm_decision = ProjectMemory(id=uuid.UUID("0193c0a1-2222-7a00-8000-000000000012"), project_id=pj.id, no=12,
    kind="decision", text="A sorrend: A (PR0 → PR1 → AT1 → …)", state="accepted", cloud=True, source="user",
    conversation_id=conv.id, closes_id=None, closed_note=None, created_by="pixel",
    created_at=t0 - timedelta(days=1), updated_at=t0 - timedelta(days=1), decided_at=t0 - timedelta(days=1),
    closed_at=None)
pm_open = ProjectMemory(id=uuid.UUID("0193c0a1-2222-7a00-8000-000000000014"), project_id=pj.id, no=14,
    kind="open", text="N1195: a következő lépések elvesztését gép nem ellenőrzi", state="accepted",
    cloud=False, source="handoff", conversation_id=conv.id, closes_id=None, closed_note=None,
    created_by="handoff", created_at=t0 - timedelta(hours=5), updated_at=t0 - timedelta(hours=4),
    decided_at=t0 - timedelta(hours=4), closed_at=None)
pm_closing = ProjectMemory(id=uuid.UUID("0193c0a1-2222-7a00-8000-000000000016"), project_id=pj.id, no=16,
    kind="open", text="N1195: lezárva – a lépések számot kaptak", state="proposed", cloud=False,
    source="handoff", conversation_id=conv.id, closes_id=pm_open.id, closed_note=None, created_by="handoff",
    created_at=t0 - timedelta(minutes=30), updated_at=t0 - timedelta(minutes=30), decided_at=None,
    closed_at=None)
pm_closed = ProjectMemory(id=uuid.UUID("0193c0a1-2222-7a00-8000-000000000007"), project_id=pj.id, no=7,
    kind="open", text="Kell-e szín a projekthez?", state="closed", cloud=False, source="agent",
    conversation_id=conv.id, closes_id=None, closed_note="Nem kell szín.", created_by="agent",
    created_at=t0 - timedelta(days=2), updated_at=t0 - timedelta(hours=1), decided_at=t0 - timedelta(days=2),
    closed_at=t0 - timedelta(hours=1))
pf_readme = ProjectFile(id=uuid.UUID("0193c0a2-3333-7a00-8000-000000000001"), project_id=pj.id,
    name="README.md", source="upload", link_path=None, disk_name="0193c0a2-README.md", mime="text/markdown",
    size_bytes=4263, sha256="e3687095acdd97a06dc19f85bb3fbb22",
    text_state="ok", text_chars=4180, summary="A Delve app áttekintése és a build lépései.", cloud=True,
    always=True, superseded=False, snapshot_at=None, created_by="pixel", created_at=t0 - timedelta(days=8),
    updated_at=t0 - timedelta(days=8))
pf_link = ProjectFile(id=uuid.UUID("0193c0a2-3333-7a00-8000-000000000002"), project_id=pj.id,
    name="pubspec.yaml", source="link", link_path="~/delve-app/pubspec.yaml", disk_name=None,
    mime="application/yaml", size_bytes=0, sha256=None, text_state="none", text_chars=None, summary=None,
    cloud=False, always=False, superseded=False, snapshot_at=None, created_by="pixel",
    created_at=t0 - timedelta(hours=2), updated_at=t0 - timedelta(hours=2))
pf_old = ProjectFile(id=uuid.UUID("0193c0a2-3333-7a00-8000-000000000003"), project_id=pj.id,
    name="Átadó – J8b-3 terv – 2026-12-12 1810.md", source="upload", link_path=None,
    disk_name="0193c0a2-atado.md", mime="text/markdown", size_bytes=9120, sha256="ab" * 16,
    text_state="ok", text_chars=8800, summary=None, cloud=False, always=False, superseded=True,
    snapshot_at=None, created_by="handoff", created_at=t0 - timedelta(days=9),
    updated_at=t0 - timedelta(days=1))
pj_out = project_out(pj, pj_counts)
pj_block_size = {"chars": 14880, "tokens": 6200, "memory_in": 14, "memory_more": 0,
    "memory_budget_chars": 7200, "always_chars": 4180, "warn": False}
pj_memory = [memory_out(pm_closed), memory_out(pm_decision), memory_out(pm_open),
    memory_out(pm_closing, closes_no=14)]
pj_files = [file_out(pf_readme), file_out(pf_link), file_out(pf_old)]
pj_context = general_context(pj, [pm_decision, pm_open], [pf_readme, pf_link], {pf_readme.id: "# Delve\n"})
ho_first = Handoff(id=uuid.UUID("0193c0a3-4444-7a00-8000-000000000001"), conversation_id=conv.id,
    project_id=pj.id, status="done", depth="thorough", mode="new", language="Hungarian", upto_message_id=412,
    step=3, steps=3, failures=0, text="## 1. Cél\nA Projects a telefonon.\n",
    facts="- chat: Kernel and CPU count", check={"count": 1, "kinds": {"path_unverified": 1},
        "issues": [{"kind": "path_unverified", "value": "~/delve-app/lib/app/projects.dart", "closest": None}]},
    work={"parts": 2, "fixed": {"kept": True, "before": 2, "after": 1}, "redacted": 1,
        "proposals": {"proposed": 3, "accepted": 0, "skipped": 1}},
    times=[{"step": "map 1", "s": 41.2, "preset": "qwen4-35b-a3b-q6-256k", "prompt_tokens": 30110,
        "completion_tokens": 612}, {"step": "write", "s": 96.4, "preset": "qwen4-35b-a3b-q6-256k",
        "prompt_tokens": 31880, "completion_tokens": 1710}],
    file_id=pf_old.id, note_id=None, previous_id=None,
    continued_in="c_acdc36fe03ca446b95eb448bd965a828", decision_from=2796, decision_to=2803, open_from=1198,
    open_to=1201, error=None, created_by="pixel", created_at=t0 - timedelta(days=9),
    updated_at=t0 - timedelta(days=9), started_at=t0 - timedelta(days=9),
    finished_at=t0 - timedelta(days=9) + timedelta(minutes=3))
ho_next = Handoff(id=uuid.UUID("0193c0a3-4444-7a00-8000-000000000002"), conversation_id=conv.id,
    project_id=pj.id, status="running", depth="detailed", mode="consolidated", language="Hungarian",
    upto_message_id=430, step=1, steps=2, failures=0, text=None, facts=None, check=None,
    work={"wait_runs": []}, times=[], file_id=None, note_id=None, previous_id=ho_first.id,
    continued_in=None, decision_from=None, decision_to=None, open_from=None, open_to=None, error=None,
    created_by="pixel", created_at=t0, updated_at=t0, started_at=t0, finished_at=None)
ho_out = handoff_out(ho_first)
ho_plan = {"conversation_id": conv.id, "project_id": str(pj.id), "depth": "detailed", "mode": "consolidated",
    "previous_id": str(ho_first.id), "running": None, "tokens": 61240, "loaded": "ornith15-35b-a3b-apex-256k",
    "suggest": "flashnext-strata-128k",
    "writers": [
        {"preset": "ornith15-35b-a3b-apex-256k", "model": "Ornith-1.5-35B-A3B (MTP)", "active": True,
         "usable": True, "recommended": False, "ctx": 262144, "parts": 1, "est_s": 65, "est_max_s": 65,
         "measured": False},
        {"preset": "flashnext-strata-128k", "model": "Qwen3.8-Flash-Next", "active": False, "usable": True,
         "recommended": True, "ctx": 131072, "parts": 2, "est_s": 70, "est_max_s": 70, "measured": True}]}

shapes = {
    # PR1 (API 36): projects
    "projects": {"data": [pj_out], "updated_at": t0.isoformat()},
    "project": pj_out,
    "project_detail": {"project": pj_out, "memory": pj_memory, "files": pj_files, "chats": [],
        "block": pj_block_size},
    "project_block": {**pj_block_size, "block": "## Project: Delve\n(This chat is part of the user's project.)"},
    "project_block_size": pj_block_size,
    "project_context": pj_context,
    "project_context_memory": pj_context["memory"][0],
    "project_context_file": pj_context["files"][0],
    "project_search": {"query": "handoff",
        "memory": [memory_out(pm_open)],
        "files": [{"file_id": str(pf_readme.id), "name": pf_readme.name, "line": "…the handoff button…"}],
        "chats": [{"conversation_id": conv.id, "title": "Kernel and CPU count", "message_id": 412,
            "role": "assistant", "line": "…a handoff of the chat…", "created_at": t0.isoformat()}]},
    "project_search_file": {"file_id": str(pf_readme.id), "name": pf_readme.name, "line": "…the handoff button…"},
    "project_search_chat": {"conversation_id": conv.id, "title": "Kernel and CPU count", "message_id": 412,
        "role": "assistant", "line": "…a handoff of the chat…", "created_at": t0.isoformat()},
    "project_deleted": {"deleted": str(pj.id), "chats": 12},
    "project_memory": memory_out(pm_decision),
    "project_memory_closing": memory_out(pm_closing, closes_no=14),
    "project_memory_closed": memory_out(pm_closed),
    "project_file": file_out(pf_readme),
    "project_file_link": file_out(pf_link),
    "project_file_text": {"text": "# Delve\n", "chars": 4180, "offset": 0, "more": True},
    "project_in": {"id": str(pj.id), "name": "Delve", "description": "", "icon": None, "color": None,
        "instructions": "", "instructions_cloud": False, "default_kind": "agent", "default_preset": None,
        "default_general_model": None, "local_only": False, "auto_accept_handoffs": False,
        "notes_folder_id": None, "machine_path": "~/delve-app", "position": 0, "archived": False},
    "project_memory_in": {"kind": "decision", "text": "Nem lesz Dashboard-kártya.", "cloud": False,
        "state": "accepted", "conversation_id": conv.id, "closes_id": None},
    "project_memory_patch": {"text": None, "kind": None, "cloud": None, "state": "closed",
        "closed_note": "Nem kell szín."},
    "project_link_in": {"path": "~/delve-app/pubspec.yaml", "name": None, "cloud": False, "always": False},
    "project_file_patch": {"name": None, "cloud": True, "always": None, "superseded": None, "summary": None,
        "link_path": None},
    # AT1 (API 37 - 39): handoffs
    "handoffs": {"data": [ho_out, handoff_out(ho_next)], "updated_at": t0.isoformat()},
    "handoff": ho_out,
    "handoff_running": handoff_out(ho_next),
    "handoff_detail": {"handoff": ho_out, "text": ho_first.text, "facts": ho_first.facts,
        "issues": ho_first.check["issues"], "times": ho_first.times},
    "handoff_issue": {"kind": "identifier", "value": "a91d3b8", "closest": "a91d3b7"},
    "handoff_time": ho_first.times[1],
    "handoff_in": {"depth": "thorough", "mode": "consolidated", "language": "Hungarian", "memory": True},
    "handoff_plan": ho_plan,
    "handoff_writer": ho_plan["writers"][1],
    "handoff_template": hx.template("detailed", "Hungarian", mode="consolidated", with_project=True,
        decision_from=2804, open_from=1202),
    "timeline": timeline_page,
    "timeline_event": timeline_packages_row,
    "timeline_boot": tl_by_kind["boot"].detail,
    "timeline_backend_start": tl_by_kind["backend_start"].detail,
    "timeline_unit": tl_by_kind["unit_up"].detail,
    "timeline_llama": tl_by_kind["llama_switch_failed"].detail,
    "timeline_run": tl_by_kind["run_failed"].detail,
    "timeline_schedule": tl_by_kind["schedule_missed"].detail,
    "timeline_packages": timeline_packages_row["detail"],
    "timeline_package": timeline_packages_row["detail"]["packages"][0],
    "timeline_incident": tl_by_kind["incident_opened"].detail,
    "timeline_alert": al_resolved.detail,
    # the base keys only: an action's own fields (removed, bytes, ...) follow them
    "timeline_action": ac.action_entry("hermes_restart", t0 - timedelta(days=2), "pixel", "ok").detail,
    "timeline_boot_report": ac_boot.detail,
    "actions": ac_list,
    "action": ac_list["data"][2],
    "action_last": ac_list["data"][2]["last"],
    "action_one": {**ac_list["data"][2], "preview": ac_preview},
    "action_preview": ac_preview,
    # J1 (API 35): notes
    "note_folder": folder_out(nf_default),
    "note_folder_checklist": folder_out(nf_shop),
    "note_folder_stat": folder_stat_out(nf_shop, 2, 1),
    "note": note_out(note_boat),
    "note_task": note_out(note_milk),
    "note_trashed": note_out(note_old),
    "notes_changes": {"folders": [folder_out(nf_default), folder_out(nf_shop)],
                      "notes": [note_out(note_old), note_out(note_milk), note_out(note_boat)],
                      "seq": 7, "more": False, "reset": False},
    "notes_upload": {"folders": [], "notes": [note_out(note_boat), note_out(note_copy)],
                     "conflicts": [str(note_copy.id)], "seq": 9},
    "notes_folders": {"data": [folder_stat_out(nf_default, 2, 1), folder_stat_out(nf_shop, 1, 0)],
                      "seq": 7, "updated_at": t0.isoformat()},
    "note_folder_in": {"id": str(nf_shop.id), "name": "Shopping", "kind": "checklist", "position": 1,
                       "updated_at": (t0 - timedelta(days=1)).isoformat(), "deleted": False},
    "note_in": {"id": str(note_boat.id), "folder_id": str(DEFAULT_FOLDER_ID), "title": "Boat - winter jobs",
                "body": "- [ ] check the sails\n- [ ] varnish", "done": False, "pinned": True, "position": 0,
                "created_at": (t0 - timedelta(days=3)).isoformat(), "updated_at": t0.isoformat(),
                "trashed_at": None, "purged": False, "base_body_rev": 1},
    "note_new": {"id": "0193b5a5-6f70-7182-8d94-a5b6c7d8e9f0", "body": "bread", "title": "",
                 "folder_id": str(nf_shop.id), "created_at": t0.isoformat()},
    # W1 (API 33): the device that wakes the computer
    "wake": wake_out("https://delve-wake.tail4f2a9c.ts.net", "wake-test-key-000000000000000000000000000000"),
    "alerts": alerts_list,
    "alert": alerts_list["data"][0],
    "machine": machine_view,
    "machine_scope": machine_view["units"]["scopes"][0],
    "machine_unit": machine_view["units"]["scopes"][0]["watched"][0],
    "machine_failed_unit": machine_view["units"]["scopes"][0]["failed"][0],
    "machine_filesystem": machine_view["disks"]["filesystems"][0],
    "machine_disk": m_sda,
    "machine_error_top": machine_view["errors"]["top"][0],
    "machine_errors": machine_errors,
    "machine_error": machine_errors["data"][0],
    "machine_log": machine_log,
    "machine_log_line": machine_log["lines"][0],
    "brief_disk": brief["machine"]["disks"][0],
    "brief_alert": brief["alerts"]["items"][0],
    "job": job_out(job),
    "job_progress": job_out(job_progress),
    "jobs_settings": jobs_settings_out(None),
    "inbox_item": in_approval,
    "inbox_item_hit": in_hit,
    "inbox_item_story": in_story,
    "inbox_item_feed": in_feed,
    "inbox_item_switch": in_switch,
    "inbox_item_schedule": in_schedule,
    "inbox": {"data": [in_approval, in_switch, in_hit, in_feed, in_story, in_schedule],
              "done": [{**in_cleared, "done_at": (t0 - timedelta(minutes=50)).isoformat()}],
              "open": 6, "approvals": 1, "updated_at": t0.isoformat()},
    "news_item": n_item,
    "news_item_release": n_rel,
    "news_release": n_release.releases[0],
    "news_story": n_story_out,
    "news_story_failed": {**n_rel, **nw.item_out(NewsItem(**{c: getattr(n_story, c) for c in (
        "id", "source_id", "topic_id", "kind", "title", "url", "publisher", "excerpt", "published_at",
        "seen_at", "gn", "releases", "score", "why", "setup", "read_at", "saved_at", "feedback")},
        summary_hu=None, text_state="failed", text_url=None)), "others": [], "text": None, "text_at": None,
        "text_now": False,
        "text_error": "robots"},
    "news_other": nw.other_out(n_other),
    "news_section": {"topic": "sailing", "name": "Sailing", "count": 4, "week": 14, "new": 2,
                     "must": 1, "top": [n_item]},
    "news_digest": {"top": [n_item, n_rel], "new": 12, "updated_at": t0.isoformat(), "state": "ok",
                    "sources": 41, "failing": 3, "weekly": {"count": 8}},
    "news_topic": nw.topic_out(n_topic, {"sources": 7, "items_24h": 5}),
    "news_source": nw.source_out(n_source, t0 - timedelta(hours=5)),
    "news_settings": nw.settings_out({"setup": "An invented reader's desktop.", "digest_at": "07:00",
                                      "push": True, "push_max": 2}),
    "watch": watch_out(watch, watch_counts),
    "watch_item": item_out(hit),
    "conversation": conversation_out(conv),
    "message": message_out(msg),
    "message_user": message_out(umsg, [attachment_out(att)]),
    "message_context": screen_ctx,
    "attachment": attachment_out(att),
    "run": run_out(run),
    "open_run": {**run_out(Run(**{**{c: getattr(run, c) for c in ("run_id","conversation_id","thinking","origin","queued_at")},
                                    "status": "running", "started_at": t0, "ended_at": None,
                                    "usage": None, "perf": None, "error": None})), "position": 0},
    "approval": approval_out(appr),
    "tool_step": step_out(step, appr),
    "card": card_out(card),
    "system": system_running,
    "gpu": system_running["gpus"][0],
    "hermes_issue": system_running["hermes"]["issues"][0],
    "llama_model": system_running["llama"]["models"][1],
    "llama_switch": failed_switch,
    "schedule": schedule_out(brief_sched),
    "schedule_prompt": schedule_out(prompt_sched),
    # API 22: GET /api/v1/schedules/{id}/runs
    "schedule_run": schedule_run_out(Run(**{**{c: getattr(run, c) for c in (
        "conversation_id", "thinking", "usage", "perf", "model")},
        "run_id": "run_4a7c2e9b1d3f5a6c", "status": "completed", "origin": "schedule",
        "queued_at": t0 - timedelta(minutes=47), "started_at": t0 - timedelta(minutes=47),
        "ended_at": t0 - timedelta(minutes=46), "error": None}), conv.title),
    "schedule_run_failed": schedule_run_out(Run(**{**{c: getattr(run, c) for c in (
        "conversation_id", "thinking", "model")},
        "run_id": "run_0d2f4b6a8c1e3a5b", "status": "failed", "origin": "schedule",
        "queued_at": t0 - timedelta(hours=12), "started_at": t0 - timedelta(hours=12),
        "ended_at": t0 - timedelta(hours=12) + timedelta(seconds=9), "usage": None, "perf": None,
        "error": "llama-server is not running"}), None),
    "brief_payload": brief,
    "brief_incident": brief["incidents"][0],
    "card_brief": card_out(brief_card),
    "stats": stats_day,
    "stats_series": stats_day["generation"],
    "stats_point": stats_day["generation"]["points"][-1],
    "stats_day": stats_day["tokens_per_day"]["days"][-1],
    "stats_gpu": stats_day["gpus"][0],
    "tool_step_plain": step_out(ToolStep(id=98, run_id=run.run_id, tool="terminal", status="running",
        preview_start="nproc", result=None, result_raw=None, user_summary=None, duration_s=None,
        seq_started=9, seq_completed=None, approval_request_id=None)),
    # DA2: GET /api/v1/mirror (the desktop agent asked three seconds ago)
    "mirror": mirror_out(connected=True, seen_s=3.2),
    # P1: GET /api/v1/persona (an invented person; one section and one topic for General)
    "persona": persona_out(persona, Path("/var/lib/delve-persona")),
    "persona_section": section_out(persona.sections[1]),
    "persona_topic": topic_out(persona.topics[1]),
    # V3a: POST /api/v1/stt (the short sample sentence, as the server corrected it)
    "stt_result": stt_out(Transcript(
        text="Nézd meg, mennyi most a Balaton vízállása Siófoknál, és írd meg röviden.",
        seconds=6.7, ms=339)),
    # V3c: POST /api/v1/tts/prepare (a short answer as the voice reads it)
    "tts_plan": plan_out(prepare_speech(
        "A Balaton vízállása Siófoknál **118 cm**, 2 cm-rel magasabb, mint tegnap.\n\n"
        "```bash\ncurl -s https://www.vizugy.hu/\n```")),
}
c, m, a = shapes["conversation"], shapes["message"], shapes["approval"]
base = {"conversation_id": conv.id, "run_id": run.run_id}
events = {
    "conversation.created": c,
    "conversation.updated": {**c, "title": None, "context": {**c["context"], "tokens": None, "pct": None, "warn": False, "measured_at": None}},
    "message.created": {"conversation_id": conv.id, "message": m},
    "message.updated": {"conversation_id": conv.id, "message": {**m, "status": "streaming"}},
    "message.delta": {**base, "message_id": 412, "delta": "Kernel "},
    "message.interim": {**base, "message_id": 412, "text": "I'll check uname and nproc."},
    "run.queued": {"conversation_id": conv.id, "run_id": "q_7d1f0c2b9a8e4f6d", "position": 1, "thinking": True, "origin": "app"},
    "run.started": {**base, "queued_id": "q_7d1f0c2b9a8e4f6d", "thinking": True},
    "run.updated": {**base, "status": "waiting_for_approval"},
    "run.finished": {**base, "status": "completed", "usage": run.usage, "error": None},
    "tool.started": {**base, "step": shapes["tool_step_plain"]},
    "tool.completed": {**base, "step": shapes["tool_step"]},
    "approval.request": {**a, "step_id": 97},
    "approval.updated": {**a, "status": "denied", "choice": "deny", "decided_by": "pixel", "responded_at": (t0 + timedelta(seconds=4)).isoformat()},
    "reasoning.final": {**base, "message_id": 412, "text": "17 times 23 is 391."},
    "context.updated": {**base, "tokens": 8728, "max": 65536, "pct": 13.3, "warn": False, "source": "final_read", "measured_at": t0.isoformat(), "final": True},
    "health.status": {"hermes": "ok", "hermes_version": "0.22.2"},
    "card.new": card_out(card),
    "system.updated": system_stopped,
    "schedule.updated": schedule_out(prompt_sched),
    "schedule.deleted": {"id": str(prompt_sched.id)},
    "watch.updated": watch_out(watch, watch_counts),
    "watch.item": item_out(hit),
    "news.updated": {"new": 3, "texts": 1, "updated_at": t0.isoformat()},
    "inbox.updated": {"open": 5, "updated_at": t0.isoformat()},
    "jobs.updated": {"running": 2, "updated_at": t0.isoformat()},
    "machine.updated": {"state": "warn", "updated_at": t0.isoformat()},
    "timeline.updated": {"latest_id": 200, "updated_at": t0.isoformat()},
    "alerts.updated": {"firing": 3, "unacked": 2, "severity": "alert", "updated_at": t0.isoformat()},
    "actions.updated": {"name": "pacman_cache", "updated_at": t0.isoformat()},
    "notes.updated": {"seq": 7, "by": "agent", "updated_at": t0.isoformat()},
    "projects.updated": {"project_id": str(pj.id), "what": "memory", "by": "handoff", "updated_at": t0.isoformat()},
    "handoffs.updated": {"id": str(ho_next.id), "conversation_id": conv.id, "project_id": str(pj.id), "status": "running", "step": 1, "steps": 2, "updated_at": t0.isoformat()},
    "error": {"code": "thinking_route_not_applied", "ref_id": run.run_id, "message": "The thinking run did not use the thinking provider."},
}
for k, v in events.items():
    p = protocol.check_event(k, v)
    assert p is None, (k, p)
assert set(events) == set(protocol.SERVER_EVENTS)
connection = {
    "hello.ok": {"server_version": "0.1.0", "api_revision": API_REVISION, "revision": "eb4045ed6a94", "hermes": "ok",
                 "hermes_version": "0.22.2", "thinking_route": {"ok": True, "run_id": run.run_id, "at": t0.isoformat()},
                 "epoch": "9f8e7d6c5b4a3921", "seq": 1042, "resync_required": False},
    "meta": {"server_version": "0.1.0", "api_revision": API_REVISION, "revision": "eb4045ed6a94", "python": "3.14.8",
             "hermes_expected_version": "0.22.2", "approval_timeout_s": 300, "stt_max_s": 60.0,
             "tts": True},
    "status": {"server_version": "0.1.0", "api_revision": API_REVISION, "revision": None, "hermes": None,
               "hermes_version": None, "thinking_route": None},
    "history_message": {**m, "tool_steps": [shapes["tool_step"]]},
    # GET/PATCH /api/v1/devices/me (api/devices.py _device_out; no shared serializer)
    "device_me": {"id": "4f1c2b3a-9d8e-4f7a-8b6c-5d4e3f2a1b0c", "name": "pixel", "created_at": t0.isoformat(),
                  "last_seen_at": (t0 + timedelta(minutes=1)).isoformat(), "fcm": True, "push": True,
                  "notify": {"approvals": True, "run_done": False, "water": False, "brief": False, "watches": True, "system": True, "news": False, "terminal": True, "alerts": True}},
}
# the hand-made samples above keep the contract's keys
from delve.contract import contract as _contract
_shapes = _contract()["shapes"]
def _tree(v, like):
    return {k: _tree(x, like.get(k)) for k, x in v.items()} if isinstance(v, dict) and isinstance(like, dict) else True
def _like(v):
    return {k: _like(x) for k, x in v.items()} if isinstance(v, dict) else True
for _name in [k for k in _shapes if k.startswith(("project", "handoff"))]:
    assert _tree(shapes[_name], _shapes[_name]) == _like(_shapes[_name]), _name
out = {"_note": "Generated from delve-backend serializers (decision 176); keys must equal contract.json.",
       "shapes": shapes, "events": events, "connection": connection}
json.dump(out, sys.stdout, indent=2, ensure_ascii=False, default=str); print()
