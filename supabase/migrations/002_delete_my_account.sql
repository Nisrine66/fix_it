-- PROPOSITION (non exécutée) — suppression du compte de l'utilisateur connecté.
-- Un client Supabase ne peut pas supprimer un utilisateur `auth.users` seul :
-- il faut une fonction SECURITY DEFINER.
--
-- ⚠️ À valider avec l'équipe : la suppression de auth.users ne réussit que si
-- les clés étrangères (utilisateurs → artisans → demandes → messages,
-- evaluations, notifications, devis) sont en ON DELETE CASCADE, ou si
-- ces lignes sont supprimées avant. Vérifier les règles existantes.

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
begin
  if auth.uid() is null then
    raise exception 'Non authentifié';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke all on function public.delete_my_account() from public;
grant execute on function public.delete_my_account() to authenticated;
