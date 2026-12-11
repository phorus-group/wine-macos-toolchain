SCRIPTS := $(CURDIR)/scripts

.PHONY: toolchain clean

toolchain:
	$(SCRIPTS)/build.sh

clean:
	rm -rf build
