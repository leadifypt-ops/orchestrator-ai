-- Serialize public V3 submissions per restaurant before the existing capacity
-- validation runs. Capacity is shared across all slots in a service period,
-- so a per-time lock can allow simultaneous requests at different times to
-- observe the same remaining service capacity.
--
-- This is a proposal only. Do not apply until the recovery branch and remote
-- migration history have been reconciled and the concurrency checks pass.

alter function public.create_public_reservation_v3(
  text, text, text, text, date, time without time zone, integer,
  text, text, text, jsonb
) rename to create_public_reservation_v3_unlocked;

revoke all on function public.create_public_reservation_v3_unlocked(
  text, text, text, text, date, time without time zone, integer,
  text, text, text, jsonb
) from public, anon, authenticated;

create function public.create_public_reservation_v3(
  p_restaurant_slug text,
  p_guest_name text,
  p_guest_email text,
  p_guest_phone text,
  p_requested_date date,
  p_requested_time time without time zone,
  p_party_size integer,
  p_occasion text,
  p_special_request text,
  p_experience_notes text,
  p_guest_profiles jsonb
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_restaurant_id uuid;
  v_result boolean;
begin
  select restaurant.id
  into v_restaurant_id
  from public.restaurants restaurant
  where restaurant.slug = lower(trim(p_restaurant_slug))
    and restaurant.business_id is not null;

  if v_restaurant_id is null then
    raise exception 'Restaurant is not available for public reservations'
      using errcode = '22023';
  end if;

  -- Capacity limits are shared across the restaurant's service periods and
  -- time slots. A restaurant-scoped transaction lock keeps all V3 validations
  -- for that restaurant sequential until their reservations have been inserted.
  perform pg_advisory_xact_lock(hashtextextended(v_restaurant_id::text, 49));

  select public.create_public_reservation_v3_unlocked(
    p_restaurant_slug,
    p_guest_name,
    p_guest_email,
    p_guest_phone,
    p_requested_date,
    p_requested_time,
    p_party_size,
    p_occasion,
    p_special_request,
    p_experience_notes,
    p_guest_profiles
  ) into v_result;

  return v_result;
end;
$$;

revoke all on function public.create_public_reservation_v3(
  text, text, text, text, date, time without time zone, integer,
  text, text, text, jsonb
) from public;

grant execute on function public.create_public_reservation_v3(
  text, text, text, text, date, time without time zone, integer,
  text, text, text, jsonb
) to anon, authenticated;

notify pgrst, 'reload schema';
