# Nigeria Info Live Polling Platform

A deployable Next.js + Supabase starter application for live debate polling. It includes a mobile voting page (`/`), private admin dashboard (`/admin`), and full-screen results display (`/display`).

## Important implementation notes

- This is a functional starter codebase, not a hosted service. You must connect a Supabase project and deploy it before public use.
- Browser-based anonymous polling cannot prove one human equals one vote. This implementation uses a persistent browser UUID and a database uniqueness constraint to stop repeat submissions from the same browser profile. A determined user can use another browser/device or clear site data. For stronger controls, add verified SMS/email sign-in, event-issued one-time codes, or a managed identity provider.
- The admin dashboard requires Supabase Auth users to be explicitly added to `public.admins`.
- The included voting page calls the database RPC directly with the public anon key. The service-role key is not used by the browser.
- The admin UI is intentionally a starting point; before production, add an admin role-management workflow, rate limiting/WAF, monitoring, backups, and a full 300+ concurrent-user load test.

## 1. Create Supabase project

1. Create a project at https://supabase.com/.
2. Open SQL Editor and run `supabase/schema.sql`.
3. In Project Settings → API, copy the Project URL and anon/public key.
4. In the project environment, configure the variables in `.env.example`.
5. In Authentication → Providers, enable Email. Create an admin user in Authentication → Users.
6. Copy that user's UUID and run this SQL:

```sql
insert into public.admins(user_id) values ('YOUR_AUTH_USER_UUID');
```

Do not expose the Supabase service-role key in the browser. It is not required for the normal vote flow.

## 2. Run locally

```bash
cp .env.example .env.local
# Fill in NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_ANON_KEY
npm install
npm run dev
```

Open `http://localhost:3000`, `/admin`, and `/display`.

## 3. Deploy

1. Push this folder to a private Git repository.
2. Import it into Vercel.
3. Add `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, and `NEXT_PUBLIC_SITE_URL` to Vercel environment variables.
4. Deploy. Add the deployed domain to Supabase Authentication → URL Configuration if you later enable email-based flows.
5. Sign in at `/admin`, load the starter polls, and test end-to-end.

## 4. Event-day workflow

1. Sign in at `/admin`.
2. Select **Load four starter polls** once.
3. Put the `/` QR code on event graphics and livestream holding slides. The QR is permanent; voters scan once.
4. Open the `/display` URL as an OBS Browser Source (1920×1080 recommended).
5. When the moderator announces a question, click **Open** beside that poll.
6. Click **Publish results** when ready to reveal the live chart. Close voting when the segment ends.
7. Use the display filter to show combined, venue-only or online-only results.
8. Export CSV after the debate.

## 5. Production readiness checklist

- Use a strong admin password and restrict Supabase project access.
- Test on venue Wi-Fi and mobile data, including the livestream network.
- Run a load test with at least 300 simulated voters against a staging environment.
- Confirm Realtime publication includes both `polls` and `votes` tables.
- Set up backups and monitoring.
- Consider one-time event codes or verified sign-in if duplicate-vote resistance is important. Do not describe browser fingerprinting as foolproof.
- Rehearse opening, closing, publishing and hiding results with the actual OBS scene and LED screen.

## Routes

- `/` — public voting
- `/admin` — admin control panel
- `/display` — live results screen / OBS browser source
