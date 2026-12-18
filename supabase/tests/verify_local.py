#!/usr/bin/env python3
"""
Local SQL verification for Lady's Spa (optional, not used by the app at runtime).

It applies the local stubs + migration + seed inside a single rolled-back
transaction on a local PostgreSQL instance, then exercises availability,
booking concurrency, RPC validation, RLS, storage policies and realtime
publication membership.

Prerequisites:
  - PostgreSQL server running (we used a throwaway cluster on port 55432).
  - pip install psycopg2 (already available in the project environment).
Usage:
  python supabase/tests/verify_local.py [--port 55432] [--host 127.0.0.1]
"""
from __future__ import annotations

import argparse
import sys
import uuid
from pathlib import Path

import psycopg2
from psycopg2 import errorcodes

ROOT = Path(__file__).resolve().parents[2]
STUBS = (ROOT / "supabase/tests/00_local_stubs.sql").read_text(encoding="utf-8")
MIGRATIONS = [
    p.read_text(encoding="utf-8")
    for p in sorted((ROOT / "supabase/migrations").glob("*.sql"))
]
SEED = (ROOT / "supabase/seed.sql").read_text(encoding="utf-8")

ADMIN_ID = "11111111-1111-4111-8111-111111111111"
CUSTOMER_ID = "22222222-2222-4222-8222-222222222222"
OTHER_ID = "33333333-3333-4333-8333-333333333333"


class Checker:
    def __init__(self, cur):
        self.cur = cur
        self.passed = 0
        self.failed = 0

    def check(self, condition, name, detail=""):
        if condition:
            self.passed += 1
            print(f"PASS  {name}")
        else:
            self.failed += 1
            print(f"FAIL  {name} {detail}")

    def sql(self, query, params=None, *, role=None, sub=None, expect_error=None, fetch=True, label=""):
        cur = self.cur
        cur.execute("SAVEPOINT sp")
        try:
            cur.execute("SELECT set_config('request.jwt.claim.sub', %s, true)", (sub or "",))
            if role:
                cur.execute(f"SET LOCAL ROLE {role}")
            cur.execute(query, params)
            if expect_error is not None:
                raise AssertionError(f"[{label}] expected error {expect_error} but query succeeded")
            result = cur.fetchall() if (fetch and cur.description) else None
            cur.execute("RELEASE SAVEPOINT sp")
            return result
        except psycopg2.Error as exc:
            cur.execute("ROLLBACK TO SAVEPOINT sp")
            if expect_error is None:
                raise AssertionError(f"[{label}] unexpected SQL error {exc.pgcode}: {exc.diag.message_primary}") from exc
            allowed = expect_error if isinstance(expect_error, (tuple, list, set)) else (expect_error,)
            code = exc.pgcode
            message = exc.diag.message_primary or str(exc)
            if code not in allowed:
                raise AssertionError(f"[{label}] expected SQLSTATE {allowed}, got {code}: {message}") from exc
            return ("error", code, message)
        finally:
            try:
                cur.execute("RESET ROLE")
                cur.execute("SELECT set_config('request.jwt.claim.sub', '', true)")
            except psycopg2.Error:
                pass


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=55432)
    parser.add_argument("--user", default="postgres")
    parser.add_argument("--dbname", default="postgres")
    args = parser.parse_args()

    conn = psycopg2.connect(host=args.host, port=args.port, user=args.user, dbname=args.dbname)
    conn.autocommit = False
    cur = conn.cursor()
    c = Checker(cur)

    try:
        # Clean slate inside the transaction.
        cur.execute("DROP SCHEMA IF EXISTS public CASCADE; CREATE SCHEMA public;")
        cur.execute("DROP SCHEMA IF EXISTS auth CASCADE;")
        cur.execute("DROP SCHEMA IF EXISTS storage CASCADE;")
        cur.execute("DROP PUBLICATION IF EXISTS supabase_realtime;")
        cur.execute(STUBS)
        for migration in MIGRATIONS:
            cur.execute(migration)
        cur.execute(SEED)

        # ------------------------------------------------------------ seed
        cur.execute("SELECT count(*) FROM public.services")
        c.check(cur.fetchone()[0] == 7, "seed: 7 services")
        cur.execute("SELECT count(*) FROM public.business_hours")
        c.check(cur.fetchone()[0] == 11, "seed: 11 business-hour blocks (weekdays split + Saturday)")
        cur.execute("SELECT count(*) FROM public.business_hours WHERE weekday = 0")
        c.check(cur.fetchone()[0] == 0, "seed: Sunday closed")
        cur.execute(SEED)
        cur.execute("SELECT count(*) FROM public.services")
        c.check(cur.fetchone()[0] == 7, "seed: idempotent re-run keeps 7 services")
        cur.execute("SELECT count(*) FROM public.business_hours")
        c.check(cur.fetchone()[0] == 11, "seed: idempotent re-run keeps 11 blocks")

        # Test users + profiles through the auth trigger.
        cur.execute(
            "INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES "
            "(%s, 'admin@ladysspa.co', '{\"full_name\":\"Admin Lady\"}'), "
            "(%s, 'clienta@example.com', '{\"full_name\":\"Clienta Prueba\"}'), "
            "(%s, 'otra@example.com', '{\"full_name\":\"Otra Clienta\"}')",
            (ADMIN_ID, CUSTOMER_ID, OTHER_ID),
        )
        cur.execute("UPDATE public.profiles SET role = 'admin' WHERE id = %s", (ADMIN_ID,))
        cur.execute("SELECT count(*) FROM public.profiles")
        c.check(cur.fetchone()[0] == 3, "profile trigger creates a profile for each auth user")

        # Dynamic future dates in Bogotá.
        cur.execute(
            """
            SELECT
              (now() AT TIME ZONE 'America/Bogota')::date + (((2 - EXTRACT(DOW FROM (now() AT TIME ZONE 'America/Bogota')::date)::int) + 7) % 7 + 7)::int AS tuesday,
              (now() AT TIME ZONE 'America/Bogota')::date + (((3 - EXTRACT(DOW FROM (now() AT TIME ZONE 'America/Bogota')::date)::int) + 7) % 7 + 7)::int AS wednesday,
              (now() AT TIME ZONE 'America/Bogota')::date + (((0 - EXTRACT(DOW FROM (now() AT TIME ZONE 'America/Bogota')::date)::int) + 7) % 7 + 7)::int AS sunday,
              (now() AT TIME ZONE 'America/Bogota')::date + (((6 - EXTRACT(DOW FROM (now() AT TIME ZONE 'America/Bogota')::date)::int) + 7) % 7 + 7)::int AS saturday,
              (now() AT TIME ZONE 'America/Bogota')::date - 1 AS yesterday,
              (now() AT TIME ZONE 'America/Bogota')::date + 90 AS far_future,
              (now() AT TIME ZONE 'America/Bogota')::date AS today
            """
        )
        tuesday, wednesday, sunday, saturday, yesterday, far_future, today = cur.fetchone()

        cur.execute("SELECT id FROM public.services WHERE slug = 'semipermanente'")
        semi = cur.fetchone()[0]
        cur.execute("SELECT id FROM public.services WHERE slug = 'combo-manos-pies'")
        combo = cur.fetchone()[0]
        cur.execute("SELECT id FROM public.services WHERE slug = 'manicura-spa'")
        manicure = cur.fetchone()[0]

        # ------------------------------------------------- catalog & RLS reads
        rows = c.sql("SELECT count(*) FROM public.services", role="anon")
        c.check(rows[0][0] == 7, "anon can read active services")
        c.sql("SELECT * FROM public.appointments", role="anon", expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="anon direct appointments read")
        c.check(True, "anon cannot read appointments directly (permission denied)")
        c.sql(
            "INSERT INTO public.appointments (service_id, customer_name, customer_phone, appointment_date, start_time, end_time) "
            "VALUES (%s, 'Intrusa Test', '3000000000', %s, '09:00', '10:00')",
            (semi, tuesday), role="anon", expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="anon direct insert",
        )
        c.check(True, "anon cannot insert appointments directly")

        # ---------------------------------------------------- availability
        rows = c.sql("SELECT slot_time, end_time, available, reason FROM public.get_availability(%s, %s)", (tuesday, semi), role="anon")
        c.check(len(rows) == 12, "availability: 75-min service has 12 candidate slots on a weekday", f"got {len(rows)}")
        c.check(all(r[2] for r in rows), "availability: all 12 slots available on an empty weekday")
        c.check(str(rows[0][0]) == "09:00:00" and str(rows[0][1]) == "10:15:00", "availability: first slot 09:00-10:15")
        c.check(str(rows[5][0]) == "11:30:00", "availability: last morning candidate 11:30")
        c.check(str(rows[6][0]) == "14:00:00", "availability: afternoon block starts at 14:00")
        c.check(str(rows[-1][0]) == "16:30:00" and str(rows[-1][1]) == "17:45:00", "availability: last slot 16:30-17:45 (fits before 18:00)")
        rows = c.sql("SELECT * FROM public.get_availability(%s, %s)", (sunday, semi), role="anon")
        c.check(len(rows) == 0, "availability: Sunday has no slots")
        rows = c.sql("SELECT * FROM public.get_availability(%s, %s)", (saturday, semi), role="anon")
        c.check(len(rows) == 8 and max(str(r[1]) for r in rows) <= "14:00:00", "availability: Saturday 09:00-14:00 gives 8 slots", f"got {len(rows)}")
        rows = c.sql("SELECT * FROM public.get_availability(%s, %s)", (yesterday, semi), role="anon")
        c.check(len(rows) > 0 and all(r[3] == "past" for r in rows), "availability: past date slots are labeled past")
        rows = c.sql("SELECT * FROM public.get_availability(%s, %s)", (far_future, semi), role="anon")
        c.check(len(rows) > 0 and all(r[3] == "horizon" for r in rows), "availability: beyond 60 days slots are labeled horizon")
        rows = c.sql("SELECT day, available_count FROM public.get_month_availability(%s, %s)", (tuesday.replace(day=1), semi), role="anon")
        c.check(len(rows) >= 28 and sum(r[1] for r in rows) > 0, "month availability returns a row per day with counts")
        c.check(any(r[0] == tuesday and r[1] == 12 for r in rows), "month availability: Tuesday shows 12 available slots")

        # Weekly working minutes = 5 * 480 + 300 = 2700 (45 h)
        cur.execute(
            "SELECT sum(EXTRACT(EPOCH FROM (end_time - start_time)) / 60)::int FROM public.business_hours"
        )
        c.check(cur.fetchone()[0] == 2700, "schedule: week offers 45 working hours (8h weekdays + 5h Saturday)")

        # ------------------------------------------------- RPC validation
        base = dict(p_service_id=semi, p_date=tuesday, p_start_time="10:00", p_customer_name="Valentina Prueba",
                    p_customer_phone="3001234567", p_customer_email="valen@example.com", p_notes="Diseño lila",
                    p_reference_paths=["references/2026/test-a.jpg", "references/2026/test-b.jpg"], p_source="web",
                    p_recommendation_key="aurora-bloom")
        call = (
            "SELECT public.create_appointment(%(p_service_id)s, %(p_date)s, %(p_start_time)s, %(p_customer_name)s, "
            "%(p_customer_phone)s, %(p_customer_email)s, %(p_notes)s, %(p_reference_paths)s, %(p_source)s, %(p_recommendation_key)s)"
        )
        for label, overrides, expected in [
            ("short name", {"p_customer_name": "X"}, errorcodes.INVALID_PARAMETER_VALUE),
            ("bad phone", {"p_customer_phone": "12345"}, errorcodes.INVALID_PARAMETER_VALUE),
            ("bad email", {"p_customer_email": "no-es-correo"}, errorcodes.INVALID_PARAMETER_VALUE),
            ("past date", {"p_date": yesterday}, errorcodes.INVALID_PARAMETER_VALUE),
            ("beyond horizon", {"p_date": far_future}, errorcodes.INVALID_PARAMETER_VALUE),
            ("closed hour 13:30", {"p_start_time": "13:30"}, errorcodes.INVALID_PARAMETER_VALUE),
            ("off-grid minute 10:15", {"p_start_time": "10:15"}, errorcodes.INVALID_PARAMETER_VALUE),
            ("too early in the morning", {"p_start_time": "08:30"}, errorcodes.INVALID_PARAMETER_VALUE),
            ("4 references", {"p_reference_paths": ["references/a.jpg"] * 4}, errorcodes.INVALID_PARAMETER_VALUE),
            ("bad reference path", {"p_reference_paths": ["../etc/passwd"]}, errorcodes.INVALID_PARAMETER_VALUE),
        ]:
            params = {**base, **overrides}
            res = c.sql(call, params, role="anon", expect_error=expected, label=label)
            c.check(res[0] == "error", f"booking validation rejects {label}")

        # A 150-min combo starting at 11:00 would end at 13:30, after the morning block closes.
        res = c.sql(call, {**base, "p_service_id": combo, "p_start_time": "11:00", "p_customer_name": "Combo Test",
                           "p_customer_phone": "3009990000", "p_reference_paths": []},
                    role="anon", expect_error=errorcodes.INVALID_PARAMETER_VALUE, label="combo 11:00")
        c.check(res[0] == "error", "booking validation rejects a service that does not fit inside the block (combo 11:00-13:30)")

        # --------------------------------------------------- valid booking
        res = c.sql(call, base, role="anon")
        first = res[0][0]
        c.check(first["status"] == "pending" and first["start_time"] == "10:00" and first["end_time"] == "11:15",
                "booking: anon creates pending appointment 10:00-11:15")
        c.check(first["user_id"] is None and first["service"]["slug"] == "semipermanente" and first["service"]["price_cop"] == 65000,
                "booking: guest user_id is null and service info is returned")
        c.check(len(first["references"]) == 2 and first["references"][0]["storage_path"].startswith("references/"),
                "booking: reference metadata stored")
        first_id = first["id"]

        rows = c.sql("SELECT slot_time, available, reason FROM public.get_availability(%s, %s) WHERE slot_time BETWEEN '09:00' AND '12:00' ORDER BY slot_time",
                     (tuesday, semi), role="anon")
        by_time = {str(r[0])[:5]: (r[1], r[2]) for r in rows}
        c.check(by_time["09:00"] == (False, "booked") and by_time["10:30"] == (False, "booked") and by_time["11:00"] == (False, "booked") and by_time["11:30"] == (True, "available"),
                "availability: existing booking blocks 09:00-11:00, leaves 11:30 free", str(by_time))

        # double booking + adjacent booking
        res = c.sql(call, {**base, "p_start_time": "10:30", "p_customer_name": "Otra Clienta", "p_customer_phone": "3119998888",
                           "p_customer_email": None, "p_reference_paths": []},
                    role="anon", expect_error="P0001", label="double booking")
        c.check("reservado" in res[2].lower(), "concurrency: overlapping booking raises P0001 with Spanish conflict message")
        cur.execute("SELECT count(*) FROM public.appointments")
        c.check(cur.fetchone()[0] == 1, "concurrency: rejected booking left no row behind")
        res = c.sql(call, {**base, "p_start_time": "11:30", "p_customer_name": "Camila Prueba", "p_customer_phone": "3205557777",
                           "p_customer_email": None, "p_reference_paths": [], "p_source": "android", "p_recommendation_key": None},
                    role="anon")
        second_id = res[0][0]["id"]
        c.check(res[0][0]["start_time"] == "11:30" and res[0][0]["end_time"] == "12:45" and res[0][0]["source"] == "android",
                "booking: adjacent slot 11:30-12:45 is accepted (half-open intervals)")

        # occupancy projection
        rows = c.sql("SELECT column_name FROM information_schema.columns WHERE table_schema='public' AND table_name='calendar_occupancy' ORDER BY ordinal_position")
        cols = [r[0] for r in rows]
        c.check(cols == ["appointment_id", "appointment_date", "start_time", "end_time", "updated_at"], "occupancy table has no PII columns", str(cols))
        rows = c.sql("SELECT count(*) FROM public.calendar_occupancy", role="anon")
        c.check(rows[0][0] == 2, "occupancy: 2 active rows visible to anon")

        # ------------------------------------------- authenticated customer
        res = c.sql(call, {**base, "p_date": wednesday, "p_start_time": "14:00", "p_customer_name": "Clienta Registrada",
                           "p_customer_phone": "3014445566", "p_customer_email": "clienta@example.com", "p_source": "web"},
                    role="authenticated", sub=CUSTOMER_ID)
        third_id = res[0][0]["id"]
        c.check(res[0][0]["user_id"] == CUSTOMER_ID, "booking: authenticated customer booking stores user_id")
        rows = c.sql("SELECT id FROM public.appointments", role="authenticated", sub=CUSTOMER_ID)
        c.check([r[0] for r in rows] == [third_id], "RLS: customer sees only their own appointment")
        rows = c.sql("SELECT count(*) FROM public.appointments", role="authenticated", sub=OTHER_ID)
        c.check(rows[0][0] == 0, "RLS: another customer sees zero appointments")
        rows = c.sql("SELECT * FROM public.appointment_references", role="authenticated", sub=CUSTOMER_ID)
        c.check(len(rows) == 0, "RLS: customers cannot read appointment references")
        c.sql("UPDATE public.services SET price_cop = 0 WHERE id = %s", (semi,), role="authenticated", sub=CUSTOMER_ID)
        cur.execute("SELECT price_cop FROM public.services WHERE id = %s", (semi,))
        c.check(cur.fetchone()[0] == 65000, "RLS: non-admin update on services is ignored")
        res = c.sql("UPDATE public.profiles SET role = 'admin' WHERE id = %s", (CUSTOMER_ID,), role="authenticated", sub=CUSTOMER_ID,
                    expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="role escalation")
        c.check("permiso" in res[2].lower() or "rol" in res[2].lower(), "profiles: customer cannot escalate role to admin")
        res = c.sql(
            "INSERT INTO public.services (slug, name, category, duration_min, price_cop) VALUES ('hack', 'Hack', 'manos', 30, 1)",
            role="authenticated", sub=CUSTOMER_ID, expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="customer insert service",
        )
        c.check(res[0] == "error", "RLS: customer cannot insert services")

        # ------------------------------------------------------ admin RLS
        rows = c.sql("SELECT public.is_admin()", role="authenticated", sub=ADMIN_ID)
        c.check(rows[0][0] is True, "is_admin(): true for admin profile")
        rows = c.sql("SELECT public.is_admin()", role="authenticated", sub=CUSTOMER_ID)
        c.check(rows[0][0] is False, "is_admin(): false for customer")
        rows = c.sql("SELECT count(*) FROM public.appointments", role="authenticated", sub=ADMIN_ID)
        c.check(rows[0][0] == 3, "RLS: admin reads all 3 appointments")
        rows = c.sql("SELECT id FROM public.appointments WHERE customer_email IS NULL", role="authenticated", sub=ADMIN_ID)
        c.check(len(rows) >= 1, "RLS: admin sees guest booking (null email)")
        res = c.sql("UPDATE public.appointments SET status = 'confirmed' WHERE id = %s", (first_id,), role="authenticated", sub=ADMIN_ID)
        cur.execute("SELECT status FROM public.appointments WHERE id = %s", (first_id,))
        c.check(cur.fetchone()[0] == "confirmed", "admin: can confirm an appointment")
        c.sql("UPDATE public.appointments SET status = 'cancelled' WHERE id = %s", (first_id,), role="authenticated", sub=ADMIN_ID)
        rows = c.sql("SELECT count(*) FROM public.calendar_occupancy WHERE appointment_id = %s", (first_id,), role="anon")
        c.check(rows[0][0] == 0, "occupancy: cancelling an appointment frees the slot row")
        rows = c.sql("SELECT slot_time, available, reason FROM public.get_availability(%s, %s) WHERE slot_time = '10:00'", (tuesday, semi), role="anon")
        c.check(rows[0][1] is True and rows[0][2] == "available", "availability: cancelled slot becomes available again")

        # -------------------------------------------- blocks + admin writes
        res = c.sql("INSERT INTO public.schedule_blocks (block_date, start_time, end_time, reason, created_by) VALUES (%s, '12:00', '13:00', 'Capacitación', %s) RETURNING id",
                    (saturday, ADMIN_ID), role="authenticated", sub=ADMIN_ID)
        block_id = res[0][0]
        c.check(block_id is not None, "admin: can create a schedule block")
        rows = c.sql("SELECT slot_time, reason FROM public.get_availability(%s, %s) WHERE slot_time IN ('10:30','11:00','11:30','12:00','12:30') ORDER BY slot_time",
                     (saturday, semi), role="anon")
        reasons = {str(r[0])[:5]: r[1] for r in rows}
        c.check(reasons == {"10:30": "available", "11:00": "blocked", "11:30": "blocked", "12:00": "blocked", "12:30": "blocked"},
                "availability: block marks overlapping slots blocked", str(reasons))
        res = c.sql(call, {**base, "p_date": saturday, "p_start_time": "12:00", "p_customer_name": "En Bloqueo", "p_customer_phone": "3007778888",
                           "p_customer_email": None, "p_reference_paths": []}, role="anon", expect_error="P0001", label="booking in block")
        c.check("bloqueo" in res[2].lower(), "booking: blocked slot is rejected with P0001")
        c.sql("INSERT INTO public.schedule_blocks (block_date, start_time, end_time) VALUES (%s, '09:00', '10:00')", (wednesday,),
              role="anon", expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="anon insert block")
        c.sql("INSERT INTO public.schedule_blocks (block_date, start_time, end_time) VALUES (%s, '09:00', '10:00')", (wednesday,),
              role="authenticated", sub=CUSTOMER_ID, expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="customer insert block")
        c.sql("DELETE FROM public.schedule_blocks WHERE id = %s", (block_id,), role="authenticated", sub=CUSTOMER_ID)
        cur.execute("SELECT count(*) FROM public.schedule_blocks")
        c.check(cur.fetchone()[0] == 1, "RLS: customer cannot delete blocks")
        c.sql("DELETE FROM public.schedule_blocks WHERE id = %s", (block_id,), role="authenticated", sub=ADMIN_ID)
        cur.execute("SELECT count(*) FROM public.schedule_blocks")
        c.check(cur.fetchone()[0] == 0, "admin: can delete a schedule block")

        # ---------------------------------------------- lookup and cancel
        rows = c.sql("SELECT public.lookup_appointments('300 123 4567')", role="anon")
        lookup = rows[0][0]
        c.check(len(lookup) == 1 and lookup[0]["id"] == first_id and lookup[0]["status"] == "cancelled" and lookup[0]["can_cancel"] is False,
                "lookup: normalizes phone, returns only matching appointments, cancelled cannot be cancelled again")
        c.check("references" in lookup[0] and lookup[0]["references"] == [], "lookup: never exposes reference storage paths")
        rows = c.sql("SELECT public.lookup_appointments('3205557777')", role="anon")
        lookup2 = rows[0][0]
        c.check(len(lookup2) == 1 and lookup2[0]["can_cancel"] is True, "lookup: upcoming pending/confirmed appointment is cancellable (>2h before)")
        rows = c.sql("SELECT public.lookup_appointments('3000000000')", role="anon")
        c.check(rows[0][0] == [], "lookup: unknown phone returns empty array")
        res = c.sql("SELECT public.cancel_appointment(%s, '3001234567')", (second_id,), role="anon", expect_error="P0001", label="cancel wrong phone")
        c.check(True, "cancel: wrong phone is rejected")
        rows = c.sql("SELECT public.cancel_appointment(%s, '320 555 7777')", (second_id,), role="anon")
        c.check(rows[0][0]["status"] == "cancelled" and rows[0][0]["can_cancel"] is False, "cancel: matching phone cancels appointment")
        res = c.sql("SELECT public.cancel_appointment(%s, '3205557777')", (second_id,), role="anon", expect_error="P0001", label="cancel twice")
        c.check(True, "cancel: already cancelled appointment cannot be cancelled again")

        # ----------------------------------------------- quiz submissions
        res = c.sql("SELECT public.save_quiz_submission(%s::jsonb, %s::text[], 'aurora-bloom', 'web')",
                    ('{"type":"hands","palette":"aurora"}', ["aurora-bloom", "mariposa-lila", "blanc-de-lune"]), role="anon")
        submission_id = res[0][0]
        c.check(submission_id is not None, "quiz: anon can save a quiz submission via RPC")
        c.sql("SELECT public.save_quiz_submission('[]'::jsonb, ARRAY['aurora-bloom'], 'aurora-bloom', 'web')", role="anon",
              expect_error=errorcodes.INVALID_PARAMETER_VALUE, label="quiz array answers")
        c.check(True, "quiz: non-object answers rejected")
        c.sql("SELECT public.save_quiz_submission('{}'::jsonb, ARRAY['a','b','c','d'], 'aurora-bloom', 'web')", role="anon",
              expect_error=errorcodes.INVALID_PARAMETER_VALUE, label="quiz 4 results")
        rows = c.sql("SELECT count(*) FROM public.quiz_submissions", role="authenticated", sub=CUSTOMER_ID)
        c.check(rows[0][0] == 0, "RLS: customers cannot read quiz submissions")
        rows = c.sql("SELECT count(*) FROM public.quiz_submissions", role="authenticated", sub=ADMIN_ID)
        c.check(rows[0][0] == 1, "RLS: admin can read quiz submissions")

        # ------------------------------------------------- storage policies
        c.sql("INSERT INTO storage.objects (bucket_id, name) VALUES ('appointment-references', 'references/2026-12-17/img.jpg')", role="anon")
        c.check(True, "storage: anon can upload under references/")
        c.sql("INSERT INTO storage.objects (bucket_id, name) VALUES ('appointment-references', 'other/img.jpg')", role="anon",
              expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="storage bad prefix")
        c.check(True, "storage: anon upload outside references/ is blocked")
        rows = c.sql("SELECT count(*) FROM storage.objects", role="anon")
        c.check(rows[0][0] == 0, "storage: anon cannot list reference objects")
        rows = c.sql("SELECT count(*) FROM storage.objects", role="authenticated", sub=CUSTOMER_ID)
        c.check(rows[0][0] == 0, "storage: customer cannot list reference objects")
        rows = c.sql("SELECT count(*) FROM storage.objects", role="authenticated", sub=ADMIN_ID)
        c.check(rows[0][0] == 1, "storage: admin can list reference objects")
        cur.execute("SELECT public, file_size_limit, allowed_mime_types FROM storage.buckets WHERE id = 'appointment-references'")
        bucket = cur.fetchone()
        c.check(bucket[0] is False and bucket[1] == 5242880 and set(bucket[2]) == {"image/jpeg", "image/png", "image/webp"},
                "storage: bucket is private, 5 MB limit, JPEG/PNG/WebP only")

        # ----------------------------------------- constraints / realtime
        res = c.sql("SELECT public.create_appointment(%s, %s, '16:00', 'Fuera de bloque', '3001112222', NULL, '', '{}', 'web', NULL)",
                    (combo, saturday), role="anon", expect_error=errorcodes.INVALID_PARAMETER_VALUE, label="Saturday combo at 16:00")
        c.check(True, "booking: Saturday 16:00 rejected (spa closes at 14:00)")
        cur.execute("SELECT count(*) FROM public.get_availability(%s, %s) WHERE available AND slot_time >= '16:00'", (saturday, combo))
        c.check(cur.fetchone()[0] == 0, "availability: combo has no Saturday slots starting 16:00")

        cur.execute("SELECT tablename FROM pg_publication_tables WHERE pubname = 'supabase_realtime' ORDER BY tablename")
        pubs = [r[0] for r in cur.fetchall()]
        c.check("calendar_occupancy" in pubs and "schedule_blocks" in pubs, "realtime: calendar_occupancy and schedule_blocks are published", str(pubs))

        # Direct exclusion constraint is a second line of defence (even if RPC validation is bypassed).
        # The registered customer's active appointment is Wednesday 14:00-15:15.
        res = c.sql(
            "INSERT INTO public.appointments (service_id, customer_name, customer_phone, appointment_date, start_time, end_time, status) "
            "VALUES (%s, 'Directa Test', '3001234567', %s, '14:30', '15:30', 'confirmed')",
            (semi, wednesday), expect_error=errorcodes.EXCLUSION_VIOLATION, label="direct overlap insert",
        )
        c.check(res[0] == "error", "constraint: exclusion constraint rejects a raw overlapping insert (23P01)")
        # Same insert with a non-active status is allowed by the partial exclusion constraint.
        c.sql(
            "INSERT INTO public.appointments (service_id, customer_name, customer_phone, appointment_date, start_time, end_time, status) "
            "VALUES (%s, 'Directa Cancelada', '3001234567', %s, '14:30', '15:30', 'cancelled')",
            (semi, wednesday),
        )
        c.check(True, "constraint: partial exclusion constraint allows non-active overlapping rows")

        # ------------------------------------------- email notification events
        def event_types(appointment_id):
            cur.execute("SELECT event_type FROM public.email_events WHERE appointment_id = %s ORDER BY created_at, event_type", (appointment_id,))
            return [r[0] for r in cur.fetchall()]

        # Existing flow: first booking (email given) was created -> confirmed -> cancelled (admin fallback when cancelled_by null).
        c.check(set(event_types(first_id)) == {"created", "confirmed", "cancelled_by_admin"},
                "email: created, confirmed and cancelled_by_admin queued for first booking", str(event_types(first_id)))
        # Second booking had no email, so it never generates email events.
        c.check(event_types(second_id) == [], "email: appointment without email generates no events", str(event_types(second_id)))
        cur.execute("SELECT recipient_email, payload->>'service_name', payload->>'appointment_date', payload->>'start_time' FROM public.email_events WHERE appointment_id = %s AND event_type = 'created'", (first_id,))
        ev = cur.fetchone()
        c.check(ev == ("valen@example.com", "Semipermanente + diseño", str(tuesday), "10:00"),
                "email: snapshot stores normalized recipient, service, date and start time", str(ev))

        # A new booking with an email goes through no_show -> pending -> confirmed -> cancelled by admin.
        res = c.sql(call, {**base, "p_date": tuesday, "p_start_time": "14:00", "p_customer_name": "Eventos Prueba",
                           "p_customer_phone": "3004445555", "p_customer_email": "Avisos@Example.com",
                           "p_reference_paths": [], "p_recommendation_key": None}, role="anon")
        ev_id = res[0][0]["id"]
        c.check(event_types(ev_id) == ["created"], "email: create booking enqueues created event (lowercased email)")
        cur.execute("SELECT recipient_email FROM public.email_events WHERE appointment_id = %s", (ev_id,))
        c.check(cur.fetchone()[0] == "avisos@example.com", "email: recipient email normalized to lowercase")
        c.sql("UPDATE public.appointments SET status = 'no_show' WHERE id = %s", (ev_id,), role="authenticated", sub=ADMIN_ID)
        c.check("no_show" in event_types(ev_id), "email: admin marking no_show enqueues no_show event")
        c.sql("UPDATE public.appointments SET status = 'pending', cancelled_by = NULL WHERE id = %s", (ev_id,), role="authenticated", sub=ADMIN_ID)
        c.sql("UPDATE public.appointments SET status = 'confirmed' WHERE id = %s", (ev_id,), role="authenticated", sub=ADMIN_ID)
        c.sql("UPDATE public.appointments SET status = 'pending', cancelled_by = NULL WHERE id = %s", (ev_id,), role="authenticated", sub=ADMIN_ID)
        c.sql("UPDATE public.appointments SET status = 'confirmed' WHERE id = %s", (ev_id,), role="authenticated", sub=ADMIN_ID)
        c.check(event_types(ev_id).count("confirmed") == 1, "email: repeated confirmation does not duplicate event (idempotent queue)")
        c.sql("UPDATE public.appointments SET status = 'cancelled', cancelled_by = 'admin' WHERE id = %s", (ev_id,), role="authenticated", sub=ADMIN_ID)
        c.check(set(event_types(ev_id)) == {"created", "no_show", "confirmed", "cancelled_by_admin"} and len(event_types(ev_id)) == 4,
                "email: lifecycle queues created, no_show, confirmed, cancelled_by_admin exactly once", str(event_types(ev_id)))
        cur.execute("SELECT payload->>'status', payload->>'cancelled_by' FROM public.email_events WHERE appointment_id = %s AND event_type = 'cancelled_by_admin'", (ev_id,))
        c.check(cur.fetchone() == ("cancelled", "admin"), "email: cancelled_by_admin snapshot records actor admin")

        # Direct update of cancelled_by to an invalid value is rejected.
        c.sql("UPDATE public.appointments SET cancelled_by = 'otro' WHERE id = %s", (ev_id,), expect_error=errorcodes.CHECK_VIOLATION, label="invalid cancelled_by")
        c.check(True, "constraint: cancelled_by only accepts customer/admin/null")

        # Client self-cancellation via RPC with email -> cancelled_by_customer event and actor persisted.
        res = c.sql(call, {**base, "p_date": saturday, "p_start_time": "10:00", "p_customer_name": "Clienta Cancela",
                           "p_customer_phone": "3004448888", "p_customer_email": "cliente.cancela@example.com",
                           "p_reference_paths": [], "p_recommendation_key": None}, role="anon")
        cancel_id = res[0][0]["id"]
        rows = c.sql("SELECT public.cancel_appointment(%s, '3004448888')", (cancel_id,), role="anon")
        c.check(rows[0][0]["status"] == "cancelled" and rows[0][0]["cancelled_by"] == "customer",
                "cancel RPC: returns status cancelled and cancelled_by customer")
        cur.execute("SELECT status, cancelled_by FROM public.appointments WHERE id = %s", (cancel_id,))
        c.check(cur.fetchone() == ("cancelled", "customer"), "cancel RPC: persists cancelled_by = customer")
        c.check(set(event_types(cancel_id)) == {"created", "cancelled_by_customer"},
                "email: client cancellation queues cancelled_by_customer (not cancelled_by_admin)", str(event_types(cancel_id)))

        # No email registered -> no events even after cancellation.
        res = c.sql(call, {**base, "p_date": wednesday, "p_start_time": "16:00", "p_customer_name": "Sin Correo",
                           "p_customer_phone": "3004449999", "p_customer_email": None,
                           "p_reference_paths": [], "p_recommendation_key": None}, role="anon")
        no_email_id = res[0][0]["id"]
        c.sql("UPDATE public.appointments SET status = 'cancelled', cancelled_by = 'admin' WHERE id = %s", (no_email_id,), role="authenticated", sub=ADMIN_ID)
        c.check(event_types(no_email_id) == [], "email: null email never queues events")

        # RLS: email_events is admin-only and clients cannot inject rows.
        rows = c.sql("SELECT count(*) FROM public.email_events", role="authenticated", sub=CUSTOMER_ID)
        c.check(rows[0][0] == 0, "RLS: customer reads zero email_events")
        c.sql("SELECT count(*) FROM public.email_events", role="anon", expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="anon email_events read")
        c.check(True, "RLS: anon cannot read email_events")
        c.sql("INSERT INTO public.email_events (appointment_id, event_type, recipient_email) VALUES (%s, 'created', 'x@example.com')", (ev_id,),
              role="authenticated", sub=ADMIN_ID, expect_error=errorcodes.INSUFFICIENT_PRIVILEGE, label="client insert email_events")
        c.check(True, "RLS: authenticated clients cannot insert email_events directly")
        rows = c.sql("SELECT count(*) FROM public.email_events", role="authenticated", sub=ADMIN_ID)
        c.check(rows[0][0] >= 8, "RLS: admin can read queued email events", f"count={rows[0][0] if rows else None}")

        print(f"\nRESULT: {c.passed} passed, {c.failed} failed")
        return 1 if c.failed else 0
    except Exception as exc:  # noqa: BLE001
        print(f"\nABORTED: {exc}")
        return 2
    finally:
        conn.rollback()
        cur.close()
        conn.close()


if __name__ == "__main__":
    sys.exit(main())
