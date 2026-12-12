# Copyright 2026 The osvbng Authors
# Licensed under the GNU Affero General Public License v3.0 or later.
# SPDX-License-Identifier: AGPL-3.0-or-later

INVENTORY ?= inventory/lab
VENV := .venv
ANSIBLE := $(VENV)/bin/ansible-playbook -i $(INVENTORY)

.PHONY: setup lint discover deploy cabling runners

setup:
	python3 -m venv $(VENV)
	$(VENV)/bin/pip install -q -r requirements.txt

lint:
	$(VENV)/bin/ansible-lint

discover:
	$(ANSIBLE) discover.yml

deploy:
	$(ANSIBLE) site.yml

cabling:
	$(ANSIBLE) cabling.yml

runners:
	$(ANSIBLE) site.yml --tags runner
