create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  v_congregation_id uuid;
  v_congregation_code text;
  v_congregation_name text;
  v_setup_code text;
  v_role_id text;
  v_status text;
  v_congregation_match_count bigint;
begin
  v_congregation_code := nullif(new.raw_user_meta_data ->> 'congregation_code', '');
  v_congregation_name := nullif(btrim(new.raw_user_meta_data ->> 'congregation_name'), '');
  v_setup_code := nullif(new.raw_user_meta_data ->> 'setup_code', '');
  v_congregation_id := null;
  v_role_id := null;
  v_status := 'pending';
  if not exists (select 1 from public.congregations) then
    if v_setup_code is not null and exists (select 1 from public.setup_secrets where code = v_setup_code) then
      insert into public.congregations (name, code)
      values (coalesce(v_congregation_name, 'Mon Assemblée'), coalesce(v_congregation_code, 'MON-ASSEMBLEE'))
      returning id into v_congregation_id;
      delete from public.setup_secrets;
      v_role_id := 'LOCAL_ADMIN';
      v_status := 'active';
    end if;
  else
    select c.id into v_congregation_id
    from public.congregations c
    where c.code = v_congregation_code and c.status = 'active';
    if v_congregation_id is not null then
      v_role_id := 'PROCLAIMER';
      v_status := 'active';
    elsif v_congregation_code is null and v_congregation_name is not null then
      select count(*) into v_congregation_match_count
      from public.congregations c
      where c.status = 'active'
        and lower(btrim(c.name)) = lower(v_congregation_name);
      if v_congregation_match_count = 1 then
        select c.id into v_congregation_id
        from public.congregations c
        where c.status = 'active'
          and lower(btrim(c.name)) = lower(v_congregation_name);
        if v_congregation_id is not null then
          v_role_id := 'PROCLAIMER';
          v_status := 'active';
        end if;
      end if;
    end if;
  end if;
  insert into public.profiles (id, email, full_name, congregation_id, role_id, status)
  values (new.id, new.email, coalesce(new.raw_user_meta_data ->> 'full_name', ''), v_congregation_id, v_role_id, v_status)
  on conflict (id) do nothing;
  return new;
end;
$$;
