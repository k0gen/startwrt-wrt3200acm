ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
include $(ROOT)/upstream.lock

.PHONY: fetch apply web binary apk firmware image clean check-upstream

fetch:
	$(ROOT)/scripts/fetch.sh

apply: fetch
	$(ROOT)/scripts/apply.sh

web: apply
	$(ROOT)/scripts/web.sh

binary: web
	$(ROOT)/scripts/binary.sh

apk: binary
	$(ROOT)/scripts/apk.sh

firmware:
	$(ROOT)/scripts/image.sh

image: apk firmware

check-upstream:
	$(ROOT)/scripts/check-upstream.sh

clean:
	rm -rf $(ROOT)/work $(ROOT)/results
