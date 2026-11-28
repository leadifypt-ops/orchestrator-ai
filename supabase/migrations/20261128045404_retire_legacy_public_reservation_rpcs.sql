-- Remove direct public access to the legacy reservation RPCs. The public API
-- route now requires reviewed guest profiles and uses V3, which revalidates
-- readiness and capacity before creating a reservation.

revoke all on function public.create_public_reservation_v1(
  text, text, text, text, date, time without time zone, integer,
  text, text, text[], text[], text[], text[], text, text
) from public, anon, authenticated;

revoke all on function public.create_public_reservation_v2(
  text, text, text, text, date, time without time zone, integer,
  text, text, text, jsonb
) from public, anon, authenticated;
