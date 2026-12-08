const titles = {
  morning: "아침 일본어 · 회상 카드",
  noon: "점심 일본어 · 짧은 듣기",
  evening: "저녁 일본어 · 상황 말하기",
} as const;
type Slot = keyof typeof titles;
type Status = "retry" | "sent" | "invalid" | "expired" | "failed";
type Job = {
  device_id: string;
  quiz_date: string;
  slot: Slot;
  fcm_fid: string;
  attempt: number;
  expires_at: string;
};
type Credential = {
  client_email: string;
  private_key: string;
  project_id: string;
};

const encoder = new TextEncoder();

function base64url(data: Uint8Array) {
  return btoa(String.fromCharCode(...data))
    .replaceAll("+", "-").replaceAll("/", "_").replace(/=+$/, "");
}

function equalSecret(candidate: string, expected: string) {
  const a = encoder.encode(candidate);
  const b = encoder.encode(expected);
  if (a.length !== b.length) return false;
  let difference = 0;
  for (let i = 0; i < a.length; i++) difference |= a[i] ^ b[i];
  return difference === 0;
}

async function accessToken(credential: Credential) {
  const now = Math.floor(Date.now() / 1000);
  const endpoint = "https://oauth2.googleapis.com/token";
  const header = base64url(
    encoder.encode(JSON.stringify({ alg: "RS256", typ: "JWT" })),
  );
  const claims = base64url(encoder.encode(JSON.stringify({
    iss: credential.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: endpoint,
    iat: now,
    exp: now + 3600,
  })));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(
      atob(credential.private_key.replace(/-----[^-]+-----|\s/g, "")),
      (c) => c.charCodeAt(0),
    ),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const payload = header + "." + claims;
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    encoder.encode(payload),
  );
  const response = await fetch(endpoint, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: payload + "." + base64url(new Uint8Array(signature)),
    }),
    signal: AbortSignal.timeout(8000),
  });
  if (!response.ok) throw new Error("FCM authentication failed");
  const data = await response.json();
  if (typeof data.access_token !== "string") {
    throw new Error("FCM token missing");
  }
  return data.access_token as string;
}

async function deliver(
  job: Job,
  project: string,
  token: string,
): Promise<{ status: Status; delay?: number }> {
  const ttl = Math.floor((Date.parse(job.expires_at) - Date.now()) / 1000);
  if (ttl <= 0) return { status: "expired" };
  try {
    const response = await fetch(
      "https://fcm.googleapis.com/v1/projects/" + encodeURIComponent(project) +
        "/messages:send",
      {
        method: "POST",
        headers: {
          Authorization: "Bearer " + token,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            fid: job.fcm_fid,
            notification: {
              title: titles[job.slot],
              body: "2~3분 퀴즈 한 번으로 오늘의 일본어를 이어가요.",
            },
            data: { type: "quiz", slot: job.slot, date: job.quiz_date },
            android: {
              ttl: ttl + "s",
              priority: "HIGH",
              notification: {
                channel_id: "haru_quiz",
                tag: job.quiz_date + "-" + job.slot,
              },
            },
          },
        }),
        signal: AbortSignal.timeout(8000),
      },
    );
    if (response.ok) return { status: "sent" };
    const issue = await response.json().catch(() => null);
    if (
      Array.isArray(issue?.error?.details) &&
      issue.error.details.some((detail: Record<string, unknown>) =>
        detail.errorCode === "UNREGISTERED"
      )
    ) {
      return { status: "invalid" };
    }
    if (
      [401, 403, 408, 429].includes(response.status) || response.status >= 500
    ) {
      const retryAfter = response.headers.get("Retry-After");
      const seconds = retryAfter && /^\d+$/.test(retryAfter)
        ? Number(retryAfter)
        : 0;
      const date = retryAfter ? Date.parse(retryAfter) : NaN;
      const delay = Math.max(
        60,
        seconds,
        Number.isFinite(date) ? Math.ceil((date - Date.now()) / 1000) : 0,
      );
      return { status: "retry", delay: Math.min(1800, delay) };
    }
    return { status: "failed" };
  } catch {
    return { status: "retry" };
  }
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return new Response(null, { status: 405 });
  const sharedKey = Deno.env.get("HARU_CRON_KEY");
  if (
    !sharedKey ||
    !equalSecret(request.headers.get("x-haru-cron-key") ?? "", sharedKey)
  ) {
    return new Response(null, { status: 401 });
  }
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const service = Deno.env.get("FCM_SERVICE_ACCOUNT_JSON");
  if (!url || !key || !service) {
    return Response.json({ error: "dispatcher_not_configured" }, {
      status: 503,
    });
  }

  const rpc = async (name: string, params: Record<string, unknown>) => {
    const response = await fetch(url + "/rest/v1/rpc/" + name, {
      method: "POST",
      headers: {
        apikey: key,
        Authorization: "Bearer " + key,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(params),
      signal: AbortSignal.timeout(8000),
    });
    if (!response.ok) throw new Error("Dispatcher RPC failed");
    return response;
  };

  try {
    const jobs = await (await rpc("claim_due_quizzes", { batch_size: 40 }))
      .json() as Job[];
    if (!jobs.length) return Response.json({ claimed: 0, recorded: 0 });
    const credential = JSON.parse(service) as Credential;
    const token = await accessToken(credential);
    // Keep the number of simultaneous requests bounded within each cron invocation.
    let recorded = 0;
    for (let start = 0; start < jobs.length; start += 8) {
      const results = await Promise.allSettled(
        jobs.slice(start, start + 8).map(async (job) => {
          const result = await deliver(job, credential.project_id, token);
          await rpc("finish_quiz_delivery", {
            target_id: job.device_id,
            target_date: job.quiz_date,
            target_slot: job.slot,
            target_fid: job.fcm_fid,
            attempt_number: job.attempt,
            result_status: result.status,
            retry_delay: result.delay ?? 60,
          });
        }),
      );
      recorded += results.filter((result) =>
        result.status === "fulfilled"
      ).length;
    }
    return Response.json({ claimed: jobs.length, recorded });
  } catch {
    return Response.json({ error: "dispatch_failed" }, { status: 502 });
  }
});
