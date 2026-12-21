.DEFAULT_GOAL := help

TEMP_DIR := ./.tmp

# Tool versions #################################
BENCHSTAT_VERSION := v0.0.0-20261209194708-331cfee220ce
GOLICENSES_VERSION := v5.0.1
GOLICENSES_INSTALLER_REVISION := f3d1abdad6455115783470b622a52d66323680bb

# Formatting variables #################################
BOLD := $(shell tput -T linux bold)
PURPLE := $(shell tput -T linux setaf 5)
GREEN := $(shell tput -T linux setaf 2)
CYAN := $(shell tput -T linux setaf 6)
RED := $(shell tput -T linux setaf 1)
RESET := $(shell tput -T linux sgr0)
TITLE := $(BOLD)$(PURPLE)
SUCCESS := $(BOLD)$(GREEN)

define title
	@printf "$(TITLE)%s$(RESET)\n" "$(1)"
endef

# Test variables #################################
COVERAGE_THRESHOLD := 28  # the quality gate lower threshold for unit test total % coverage (by function statements)


## Bootstrapping targets #################################

.PHONY: bootstrap
bootstrap: $(TEMP_DIR) bootstrap-go bootstrap-tools ## Download and install all tooling dependencies (+ prep tooling in the ./tmp dir)
	$(call title,Bootstrapping dependencies)

.PHONY: bootstrap-go
bootstrap-go:
	go mod download

$(TEMP_DIR):
	mkdir -p $@

.PHONY: bootstrap-tools
bootstrap-tools: $(TEMP_DIR)
	GOBIN=$(realpath $(TEMP_DIR)) go install golang.org/x/perf/cmd/benchstat@$(BENCHSTAT_VERSION)
	curl -sSfL https://raw.githubusercontent.com/khulnasoft/go-licenses/$(GOLICENSES_INSTALLER_REVISION)/golicenses.sh -o $(TEMP_DIR)/golicenses-installer.sh
	sh $(TEMP_DIR)/golicenses-installer.sh -b $(TEMP_DIR)/ $(GOLICENSES_VERSION)

.PHONY: static-analysis
static-analysis: check-go-mod-tidy check-licenses vet  ## Run all static analysis checks

.PHONY: check-licenses
check-licenses:  ## Ensure transitive dependencies are compliant with the current license policy
	$(call title,Checking for license compliance)
	$(TEMP_DIR)/golicenses check ./...

.PHONY: vet
vet:  ## Run Go's static checks
	go vet ./...


## Testing targets #################################

.PHONY: build
build:  ## Compile all Go packages for the current platform
	go build ./...

.PHONY: unit
unit: $(TEMP_DIR)  ## Run unit tests (with coverage)
	$(call title,Running unit tests)
	go test -coverprofile $(TEMP_DIR)/unit-coverage-details.txt ./...
	@.github/scripts/coverage.py $(COVERAGE_THRESHOLD) $(TEMP_DIR)/unit-coverage-details.txt

.PHONY: check-go-mod-tidy
check-go-mod-tidy:
	@ .github/scripts/go-mod-tidy-check.sh && echo "go.mod and go.sum are tidy!"


## Go package targets #################################

.PHONY: test
test:  ## Run root module tests
	@go test -v ./...

.PHONY: bench
bench: ## Run benchmarks. See https://pkg.go.dev/cmd/go#hdr-Testing_flags
	go test ./... -bench . -benchtime 5s -timeout 0 -run=XXX -cpu 1 -benchmem


## Halp! #################################

.PHONY: help
help:  ## Display this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "$(BOLD)$(CYAN)%-25s$(RESET)%s\n", $$1, $$2}'