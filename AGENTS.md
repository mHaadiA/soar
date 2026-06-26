# Repository Guidelines

## Project Structure & Module Organization

- `src/` contains the React/Vite frontend. UI is organized under `src/components`, shared API access under `src/services`, Supabase setup under `src/lib`, and shared TypeScript types under `src/types`.
- `backend/src/` contains the Express backend, split into `routes`, `services`, `middleware`, `config`, and `utils`.
- `public/` and `src/assets/` hold frontend static assets.
- `dist/` is the generated frontend build used by `Dockerfile.frontend`.
- `docker-compose.production.yml` defines the full stack: frontend, backend, Redis, Wazuh, MISP, TheHive, Cassandra, Elasticsearch, Cortex, and Grafana.
- `wazuh-certs/`, `wazuh-dashboard/`, and `wazuh-indexer/` contain Wazuh runtime configuration and certificates.

## Build, Test, and Development Commands

- `npm run dev`: start the frontend Vite dev server.
- `npm run build`: type-check and build the frontend into `dist/`.
- `npm run lint`: run ESLint across the frontend.
- `npm run preview`: serve the built frontend locally.
- `cd backend && npm run dev`: start the backend with `nodemon`.
- `cd backend && npm start`: start the backend normally.
- `cd backend && npm test`: run backend Jest tests.
- `docker compose -f docker-compose.production.yml up -d --build`: build and run the full Docker stack.

## Coding Style & Naming Conventions

Use TypeScript and React functional components for frontend work. Keep component filenames in `PascalCase`, such as `Dashboard.tsx`, and service/helper modules in `camelCase`, such as `api.ts`. Follow existing Tailwind utility usage. Backend code uses CommonJS JavaScript; keep route files focused on HTTP concerns and put integration logic in `backend/src/services`.

## Testing Guidelines

The backend is configured for Jest and Supertest. Add tests near backend behavior changes, using `*.test.js` or `*.spec.js` naming. The frontend currently has no test runner configured, so verify frontend changes with `npm run build` and `npm run lint`. For deployment changes, verify affected containers with `docker ps` and relevant service logs.

## Commit & Pull Request Guidelines

No Git history is available in this working tree, so use clear imperative commits, for example `fix frontend supabase bootstrap` or `add wazuh dashboard config`. Pull requests should include a short summary, affected services, verification commands, and screenshots for UI changes. Link issues or deployment notes when relevant.

## Security & Configuration Tips

Do not commit real secrets. Keep `.env` values environment-specific and rotate default passwords before production use. Avoid exposing Redis, Elasticsearch, Wazuh Indexer, or database ports unless required.
