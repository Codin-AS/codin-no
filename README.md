# codin.no

> Landing page for Codin AS — Norwegian tech consultancy.

**Stack:** Astro 5 · plain CSS · Inter font · Lucide icons · Plausible Analytics

---

## Local development

```bash
npm install
npm run dev     # http://localhost:4321
npm run build   # production build
npm run preview # preview build
```

## Project structure

```
src/
├── components/     # Nav, Hero, Services, Portfolio, About, Contact, Footer
├── layouts/Layout.astro
├── pages/
│   ├── index.astro
│   └── api/contact.ts   # Form handler stub
└── styles/global.css    # Design tokens + base styles
```

## Design

Nordic minimal — dark theme inspired by ollama.com.

| Token | Value |
|---|---|
| Background | `#0a0a0b` |
| Surface | `#111113` |
| Border | `#1e1e21` |
| Muted | `#6b6b70` |
| Body | `#a8a8ad` |
| Heading | `#f0f0f2` |
| Accent | `#00d4aa` |

## Deployment

Deployed via GitHub Actions → AWS S3 → CloudFront.

1. Run `scripts/setup-aws.sh` to provision S3 + CloudFront + Route 53 + ACM
2. Add secrets to GitHub repo:
   - `AWS_ACCESS_KEY_ID`
   - `AWS_SECRET_ACCESS_KEY`
   - `CLOUDFRONT_DISTRIBUTION_ID`
3. Push to `main` — workflow runs automatically

## Contact form

Form POSTs to `/api/contact` which currently logs submissions.
Wire to Formspree or Resend by editing `src/pages/api/contact.ts`.

## Analytics

Plausible Analytics is configured in `Layout.astro` (`data-domain="codin.no"`).
Replace the `src` with your self-hosted Plausible instance or remove entirely.
