.PHONY: bootstrap dev dev-frontend dev-backend build lint typecheck test check db-migrate docker-start docker-stop docker-status sync-push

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

db-migrate:
	pnpm db:migrate

docker-start:
	./docker-start.sh

docker-stop:
	./docker-start.sh stop

docker-status:
	./docker-start.sh status

sync-push:
	./sync.sh --push
