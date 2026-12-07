# One interface for developers AND CI: every workflow step is a target here,
# and every tool runs from a pinned container image, so "works on my machine"
# and "passes in CI" are the same thing. Only Terraform and Docker are needed.
#
#   make help

SHELL := /bin/bash
.DEFAULT_GOAL := help

STACK ?= dev
STACKS  := global dev staging prod
MODULES := $(sort $(dir $(wildcard modules/*/main.tf)))

TFLINT_VERSION   := v0.66.0
TRIVY_VERSION    := 0.77.0
CONFTEST_VERSION := v0.71.1
TFDOCS_VERSION   := 0.25.1

export TF_IN_AUTOMATION := 1
export TF_INPUT := 0
export TF_PLUGIN_CACHE_DIR ?= $(HOME)/.terraform.d/plugin-cache

DOCKER   := docker run --rm -v "$(CURDIR):/src" -w /src
TFLINT   := $(DOCKER) -v "$(HOME)/.tflint.d:/root/.tflint.d" -e GITHUB_TOKEN ghcr.io/terraform-linters/tflint:$(TFLINT_VERSION)
TRIVY    := $(DOCKER) -v "$(HOME)/.cache/trivy:/root/.cache/trivy" aquasec/trivy:$(TRIVY_VERSION)
CONFTEST := $(DOCKER) openpolicyagent/conftest:$(CONFTEST_VERSION)
TFDOCS   := $(DOCKER) quay.io/terraform-docs/terraform-docs:$(TFDOCS_VERSION)

.PHONY: help
help: ## Show this help
	@awk 'BEGIN {FS = ":.*##"} /^[a-zA-Z_-]+:.*##/ {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

# ── Quality gates (no cloud needed) ─────────────────────────────────────────

.PHONY: check
check: fmt-check validate lint sec test policy-test docs-check ## Run every offline gate (what CI runs on a PR)

.PHONY: fmt
fmt: ## Format all Terraform files
	terraform fmt -recursive

.PHONY: fmt-check
fmt-check: ## Fail if any file is not formatted
	terraform fmt -check -recursive -diff

.PHONY: validate
validate: $(TF_PLUGIN_CACHE_DIR) ## terraform validate every module and stack
	@set -e; for d in $(MODULES) live/bootstrap $(addprefix live/,$(STACKS)); do \
	  echo "validate $$d"; \
	  TF_DATA_DIR=.terraform/validate terraform -chdir=$$d init -backend=false -input=false >/dev/null; \
	  TF_DATA_DIR=.terraform/validate terraform -chdir=$$d validate -no-color >/dev/null; \
	done; echo "all valid"

.PHONY: lint
lint: ## tflint (Terraform + AWS rulesets)
	@mkdir -p $(HOME)/.tflint.d
	$(TFLINT) --init
	$(TFLINT) --recursive --format compact

.PHONY: sec
sec: ## trivy misconfiguration scan (fails on MEDIUM+)
	@mkdir -p $(HOME)/.cache/trivy
	$(TRIVY) config --exit-code 1 --severity MEDIUM,HIGH,CRITICAL --skip-dirs '**/.terraform' .

.PHONY: test
test: $(TF_PLUGIN_CACHE_DIR) ## terraform test every module (mock providers, offline)
	@set -e; for m in $(MODULES); do \
	  if ls $$m/tests/*.tftest.hcl >/dev/null 2>&1; then \
	    echo "── $$m"; \
	    terraform -chdir=$$m init -backend=false -input=false >/dev/null; \
	    terraform -chdir=$$m test -no-color | tail -1; \
	  fi; \
	done

.PHONY: policy-test
policy-test: ## Unit-test the OPA policy pack
	$(CONFTEST) verify --policy policy

.PHONY: docs
docs: ## Regenerate module README input/output tables
	@for m in $(MODULES); do $(TFDOCS) markdown table --lockfile=false --output-file README.md --output-mode inject $$m >/dev/null; done; echo "docs updated"

.PHONY: docs-check
docs-check: ## Fail if module READMEs are out of date
	@for m in $(MODULES); do $(TFDOCS) markdown table --lockfile=false --output-file README.md --output-mode inject --output-check $$m >/dev/null || exit 1; done; echo "docs up to date"

# ── Local AWS (Floci) ───────────────────────────────────────────────────────

.PHONY: up
up: ## Start the Floci AWS emulator on :4566
	docker compose up -d
	@until curl -s -o /dev/null http://localhost:4566; do sleep 1; done; echo "Floci ready — now: source scripts/floci-env.sh"

.PHONY: down
down: ## Stop Floci (all emulated resources are discarded)
	docker compose down

.PHONY: e2e
e2e: ## Full end-to-end test on Floci: deploy, assert, policy, idempotency, teardown
	./scripts/e2e.sh

# ── Deploying a stack (STACK=global|dev|staging|prod) ───────────────────────

.PHONY: bootstrap
bootstrap: ## Create the state bucket + KMS key (once per account)
	terraform -chdir=live/bootstrap init -input=false
	terraform -chdir=live/bootstrap apply

.PHONY: init
init: $(TF_PLUGIN_CACHE_DIR) ## terraform init STACK against the S3 backend
	terraform -chdir=live/$(STACK) init -reconfigure -backend-config=../backend.hcl

.PHONY: plan
plan: ## terraform plan STACK → live/STACK/tfplan
	terraform -chdir=live/$(STACK) plan -out=tfplan

.PHONY: policy
policy: plan ## Plan STACK and evaluate it against the policy pack
	terraform -chdir=live/$(STACK) show -json tfplan > live/$(STACK)/plan.json
	$(CONFTEST) test live/$(STACK)/plan.json --policy policy

.PHONY: apply
apply: ## Apply the saved plan for STACK
	terraform -chdir=live/$(STACK) apply tfplan

.PHONY: destroy
destroy: ## Destroy STACK (prod data stores are protected by policy in CI)
	terraform -chdir=live/$(STACK) destroy

.PHONY: clean
clean: ## Remove local plans and .terraform directories
	find . -name .terraform -type d -prune -exec rm -rf {} +
	find . \( -name tfplan -o -name plan.json -o -name plan.txt \) -delete

$(TF_PLUGIN_CACHE_DIR):
	@mkdir -p $@
