#!/bin/sh
# Try the library with a real Hadoop: the tests of its files, the files that each side
# writes for the other, and a word count in Pharo beside the same one in Python.
#
#     checks/hadoop/run.sh
#
# PHARO chooses the version: 130, 140 (the default) or 150. Only Docker is needed.
# Everything this makes is removed at the end, except the images of the containers.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
pharo=${PHARO:-140}
machine=pharo-distributed-machines-$pharo
name=pharo-distributed-hadoop-$pharo
run=$name-$$

# Neither Hadoop's image nor a recent virtual machine of Pharo exists for Linux on ARM.
export DOCKER_DEFAULT_PLATFORM=linux/amd64

docker build --quiet --build-arg "PHARO=$pharo" --tag "$machine" --file "$here/../machines/Dockerfile" "$here/../.." > /dev/null
docker build --quiet --build-arg "MACHINE=$machine" --tag "$name" --file "$here/Dockerfile" "$here/../.." > /dev/null

trap 'docker rm --force "$run" > /dev/null 2>&1 || true' EXIT INT TERM
docker run --init --name "$run" --hostname localhost --memory 5g "$name"
