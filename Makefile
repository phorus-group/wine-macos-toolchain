SCRIPTS := $(CURDIR)/scripts

.NOTPARALLEL:

.PHONY: toolchain deps hostlibs llvm sdk pack clean

toolchain: deps hostlibs llvm sdk pack

deps:
	$(SCRIPTS)/deps.sh

hostlibs:
	$(SCRIPTS)/hostlibs.sh

llvm:
	if [ "$${ARCH:-$$(uname -m)}" = x86_64 ]; then $(SCRIPTS)/llvm.sh; fi

sdk:
	$(SCRIPTS)/sdk.sh

pack:
	$(SCRIPTS)/pack.sh

clean:
	rm -rf build
