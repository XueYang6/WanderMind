.PHONY: bootstrap dev dev-frontend dev-backend build lint typecheck test check

bootstrap:
	pnpm bootstrap

dev:
	pnpm dev

dev-frontend:
	pnpm dev:frontend

dev-backend:
	pnpm dev:backend

build:
	pnpm build

lint:
	pnpm lint

typecheck:
	pnpm typecheck

test:
	pnpm test

check:
	pnpm check
