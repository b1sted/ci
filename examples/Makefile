# SPDX-License-Identifier: GPL-3.0
#
# Example Makefile compatible with b1sted/ci.

SHELL := /bin/sh

CC ?= cc
CLANG_FORMAT ?= clang-format
CLANG_TIDY ?= clang-tidy
CPPCHECK ?= cppcheck

UNAME_S := $(shell uname -s)

APP_NAME := app
VERSION ?= 0.1.0
VERSION_NUMBER := $(patsubst v%,%,$(VERSION))

CPPFLAGS ?=
override CPPFLAGS += -Iinclude -MMD -MP -DAPP_VERSION=\"$(VERSION_NUMBER)\"
CFLAGS ?=
LDFLAGS ?=
LDLIBS ?=

COMMON_CFLAGS := -std=c99 -Wall -Wextra -Wshadow -Wstrict-prototypes \
	-Wmissing-prototypes -Wvla -pedantic -fno-common
RELEASE_CFLAGS := $(COMMON_CFLAGS) -O2 -DNDEBUG
DEV_CFLAGS := $(COMMON_CFLAGS) -O1 -g -Werror
LEAKS_CFLAGS := $(COMMON_CFLAGS) -O1 -g -fsanitize=address,undefined \
	-fno-omit-frame-pointer
LEAKS_LDFLAGS := -fsanitize=address,undefined

ifeq ($(UNAME_S),Darwin)
	override CPPFLAGS += -D_DARWIN_C_SOURCE
	RELEASE_LDFLAGS := -Wl,-dead_strip
else ifneq (,$(filter $(UNAME_S),Linux Android))
	RELEASE_LDFLAGS := -Wl,--gc-sections -s
else
	$(error Platform $(UNAME_S) not supported)
endif

SRC_DIR := src
TEST_DIR := tests
BUILD_DIR := build
OBJ_DIR := $(BUILD_DIR)/obj
BIN_DIR := $(BUILD_DIR)/bin

RELEASE_OBJDIR := $(OBJ_DIR)/rel
DEV_OBJDIR := $(OBJ_DIR)/dev
LEAKS_OBJDIR := $(OBJ_DIR)/asan
TEST_REL_OBJDIR := $(OBJ_DIR)/test/rel
TEST_LEAKS_OBJDIR := $(OBJ_DIR)/test/asan
TEST_BIN_DIR := $(BIN_DIR)/tests

BIN := $(BIN_DIR)/$(APP_NAME)
DEV_BIN := $(BIN_DIR)/$(APP_NAME)-dev
LEAKS_BIN := $(BIN_DIR)/$(APP_NAME)-asan

SRCS := $(shell find $(SRC_DIR) -type f -name '*.c' 2>/dev/null | LC_ALL=C sort)
TEST_SRCS := $(shell find $(TEST_DIR) -type f -name '*.c' 2>/dev/null | LC_ALL=C sort)

RELEASE_OBJS := $(SRCS:%.c=$(RELEASE_OBJDIR)/%.o)
DEV_OBJS := $(SRCS:%.c=$(DEV_OBJDIR)/%.o)
LEAKS_OBJS := $(SRCS:%.c=$(LEAKS_OBJDIR)/%.o)

TEST_REL_OBJS := $(TEST_SRCS:%.c=$(TEST_REL_OBJDIR)/%.o)
TEST_LEAKS_OBJS := $(TEST_SRCS:%.c=$(TEST_LEAKS_OBJDIR)/%.o)
TEST_BINS := $(TEST_SRCS:$(TEST_DIR)/%.c=$(TEST_BIN_DIR)/rel/%)
TEST_LEAKS_BINS := $(TEST_SRCS:$(TEST_DIR)/%.c=$(TEST_BIN_DIR)/asan/%)

# Test binaries link project objects without src/main.c.
TEST_LINK_REL_OBJS := $(filter-out $(RELEASE_OBJDIR)/$(SRC_DIR)/main.o,$(RELEASE_OBJS))
TEST_LINK_LEAKS_OBJS := $(filter-out $(LEAKS_OBJDIR)/$(SRC_DIR)/main.o,$(LEAKS_OBJS))

DEPS := $(RELEASE_OBJS:.o=.d) $(DEV_OBJS:.o=.d) $(LEAKS_OBJS:.o=.d) \
	$(TEST_REL_OBJS:.o=.d) $(TEST_LEAKS_OBJS:.o=.d)

FORMAT_FILES := $(shell find include $(SRC_DIR) $(TEST_DIR) -type f \
	\( -name '*.c' -o -name '*.h' \) 2>/dev/null | LC_ALL=C sort)

ifeq ($(STATIC),1)
	ifeq ($(UNAME_S),Linux)
		RELEASE_LDFLAGS += -static
	else
		$(warning STATIC=1 is supported only on Linux; ignoring)
	endif
endif

.PHONY: all dev leaks test lint format format-check clean

all: $(BIN)

dev: $(DEV_BIN)

$(BIN): $(RELEASE_OBJS)
	@mkdir -p $(dir $@)
	$(CC) $(RELEASE_CFLAGS) $(CFLAGS) $^ -o $@ $(LDFLAGS) $(RELEASE_LDFLAGS) $(LDLIBS)

$(DEV_BIN): $(DEV_OBJS)
	@mkdir -p $(dir $@)
	$(CC) $(DEV_CFLAGS) $(CFLAGS) $^ -o $@ $(LDFLAGS) $(LDLIBS)

$(LEAKS_BIN): $(LEAKS_OBJS)
	@mkdir -p $(dir $@)
	$(CC) $(LEAKS_CFLAGS) $(CFLAGS) $^ -o $@ $(LDFLAGS) $(LEAKS_LDFLAGS) $(LDLIBS)

$(RELEASE_OBJDIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(RELEASE_CFLAGS) $(CFLAGS) $(CPPFLAGS) -c $< -o $@

$(DEV_OBJDIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(DEV_CFLAGS) $(CFLAGS) $(CPPFLAGS) -c $< -o $@

$(LEAKS_OBJDIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(LEAKS_CFLAGS) $(CFLAGS) $(CPPFLAGS) -c $< -o $@

$(TEST_REL_OBJDIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(RELEASE_CFLAGS) $(CFLAGS) $(CPPFLAGS) -c $< -o $@

$(TEST_LEAKS_OBJDIR)/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(LEAKS_CFLAGS) $(CFLAGS) $(CPPFLAGS) -c $< -o $@

$(TEST_BIN_DIR)/rel/%: $(TEST_REL_OBJDIR)/$(TEST_DIR)/%.o $(TEST_LINK_REL_OBJS)
	@mkdir -p $(dir $@)
	$(CC) $(RELEASE_CFLAGS) $(CFLAGS) $^ -o $@ $(LDFLAGS) $(LDLIBS)

$(TEST_BIN_DIR)/asan/%: $(TEST_LEAKS_OBJDIR)/$(TEST_DIR)/%.o $(TEST_LINK_LEAKS_OBJS)
	@mkdir -p $(dir $@)
	$(CC) $(LEAKS_CFLAGS) $(CFLAGS) $^ -o $@ $(LDFLAGS) $(LEAKS_LDFLAGS) $(LDLIBS)

test: $(BIN) $(TEST_BINS)
	@set -e; \
	for test_bin in $(TEST_BINS); do \
		echo "RUN $$test_bin"; \
		./$$test_bin; \
	done
	@./$(BIN) -V

leaks: $(LEAKS_BIN) $(TEST_LEAKS_BINS)
	@set -e; \
	for test_bin in $(TEST_LEAKS_BINS); do \
		echo "RUN $$test_bin"; \
		ASAN_OPTIONS=detect_leaks=1 \
		UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1 \
		./$$test_bin; \
	done

lint: format-check
	@if command -v $(CLANG_TIDY) >/dev/null 2>&1; then \
		$(CLANG_TIDY) $(SRCS) -- $(CPPFLAGS) $(RELEASE_CFLAGS); \
	elif [ "$${CI:-}" = "true" ]; then \
		echo "error: $(CLANG_TIDY) is required in CI" >&2; \
		exit 1; \
	else \
		echo "lint: $(CLANG_TIDY) not found, skipping"; \
	fi
	@if command -v $(CPPCHECK) >/dev/null 2>&1; then \
		$(CPPCHECK) --std=c99 --enable=warning,performance,portability \
			--error-exitcode=1 --quiet --inline-suppr -Iinclude \
			$(SRCS) $(TEST_SRCS); \
	elif [ "$${CI:-}" = "true" ]; then \
		echo "error: $(CPPCHECK) is required in CI" >&2; \
		exit 1; \
	else \
		echo "lint: $(CPPCHECK) not found, skipping"; \
	fi

format:
	@if [ -z "$(FORMAT_FILES)" ]; then \
		echo "format: no C sources or headers found" >&2; \
		exit 1; \
	fi
	$(CLANG_FORMAT) -i $(FORMAT_FILES)

format-check:
	@if [ -z "$(FORMAT_FILES)" ]; then \
		echo "format-check: no C sources or headers found" >&2; \
		exit 1; \
	fi
	$(CLANG_FORMAT) --dry-run --Werror $(FORMAT_FILES)

clean:
	rm -rf $(BUILD_DIR)

-include $(DEPS)
