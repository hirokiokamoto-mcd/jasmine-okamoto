.PHONY: all
all: clean fmt check-lint

.PHONY: clean
clean:
	@rm -rf build dist *.egg-info .coverage .coverage.* .eggs .pytest_cache .ruff_cache
	@find . -type f -name "*.pyc" -delete
	@find . -type d -name "__pycache__" | xargs rm -rf

.PHONY: fix-lint
fix-lint:
	@uv run ruff check --fix src tests

.PHONY: fmt
fmt:
	@uv run ruff format src tests
	@uv run sqlfmt src tests

.PHONY: check-fmt
check-fmt:
	@uv run ruff format --check src tests
	@uv run sqlfmt --check src tests

.PHONY: check-lint
check-lint: check-ruff-lint typecheck check-sqlfmt

.PHONY: check-ruff-lint
check-ruff-lint:
	@uv run ruff check src tests

.PHONY: typecheck
typecheck:
	@uv run ty check src tests

.PHONY: check-sqlfmt
check-sqlfmt:
	@uv run sqlfmt --check src tests

.PHONY: test
test:
	@uv run pytest

.PHONY: nbstripout
nbstripout:
	@files=$$(git ls-files '*.ipynb'); \
	if [ -n "$$files" ]; then uv run nbstripout $$files; fi

.PHONY: check-nbstripout
check-nbstripout:
	@files=$$(git ls-files '*.ipynb'); \
	if [ -n "$$files" ]; then uv run nbstripout --verify $$files; fi

.PHONY: check-typos
check-typos:
	@typos --format brief --force-exclude $$(git ls-files)

.PHONY: pre-commit
pre-commit:
	@prek

.PHONY: pre-commit-all
pre-commit-all:
	@prek run --all-files
