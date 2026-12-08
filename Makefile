# Tasks for meat.
#
# GIT_NOSIGN: the test suites create throwaway git repos and commit in them.
# If your global git config enables commit signing (commit.gpgsign=true),
# those commits can fail or hang waiting on a signing agent, so tests run
# with signing disabled via env vars (no config files are touched).

GIT_NOSIGN := GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=false

.PHONY: all build test vet fmt check clean

all: check build

# Build the meat binary into ./bin/meat
build:
	go build -o bin/meat ./cmd/meat

# Run all tests (with commit signing disabled for test-generated commits)
test:
	$(GIT_NOSIGN) go test ./...

# Static checks
vet:
	go vet ./...

fmt:
	gofmt -l -w .

# vet + fmt + test
check: vet fmt test

clean:
	rm -rf bin
	go clean -testcache