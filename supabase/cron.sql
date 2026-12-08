-- Set haru_project_url and haru_cron_key in Supabase Vault first.
select cron.schedule(
  'haru-daily-quiz',
  '* * * * *',
  $job$
  select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets
            where name = 'haru_project_url') || '/functions/v1/dispatch-quiz',
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-haru-cron-key', (select decrypted_secret from vault.decrypted_secrets
                         where name = 'haru_cron_key')
    ),
    body := '{}'::jsonb,
    timeout_milliseconds := 50000
  );
  $job$
);
