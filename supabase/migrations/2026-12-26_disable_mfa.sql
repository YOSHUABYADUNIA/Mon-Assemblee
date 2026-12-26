create or replace function public.requires_mfa()
returns boolean language sql stable security definer set search_path = '' as $$
  select false;
$$;
