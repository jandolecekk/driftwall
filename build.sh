#!/bin/zsh
cd "$(dirname "$0")/tools" && swiftc -O driftwall.swift -o driftwall && echo "build OK"
