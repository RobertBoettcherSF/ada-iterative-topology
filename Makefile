# Robert's laptop: GNAT 12.3 in /usr/bin, so `make test` is enough.
# Another compiler name: make test ADA_DRIVER=gcc-12
GPRBUILD ?= gprbuild
ADA_DRIVER ?= gcc
export ADA_DRIVER

.PHONY: all test clean zip web

all:
	$(GPRBUILD) -q -p -P ada_iterative_topology.gpr -XMODE=dev

test:
	./tests/check_version.sh
	$(GPRBUILD) -q -p -P ada_iterative_topology.gpr -XMODE=test
	$(GPRBUILD) -q -p -P tests/tests.gpr
	./obj/tests/smoke > obj/smoke.txt || { cat obj/smoke.txt; exit 1; }
	tail -1 obj/smoke.txt
	./bin/it --version
	./bin/it pi | tail -3
	@if ldd bin/it 2>/dev/null | grep -q libgnat; then echo "bin/it links libgnat dynamically (D-002)"; exit 1; fi
	@echo "static GNAT runtime: ok"

# Browser page (needs AdaWebPack, see build.sh; never downloads it).
web:
	./build.sh

clean:
	rm -rf obj bin zips results.txt

zip:
	./tools/make-zip.sh
