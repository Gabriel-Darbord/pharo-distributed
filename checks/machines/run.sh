#!/bin/sh
# Run the tests with a worker on another machine. The two machines are containers
# on one network. Then see that a worker with another secret is refused.
#
#     checks/machines/run.sh
#
# PHARO chooses the version: 130, 140 (the default) or 150. Only Docker is needed.
# Everything this makes is removed at the end, except the image of the containers.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
pharo=${PHARO:-140}
name=pharo-distributed-machines-$pharo
run=$name-$$

# Pharo has no recent virtual machine for Linux on ARM: an ARM computer emulates.
export DOCKER_DEFAULT_PLATFORM=linux/amd64

docker build --quiet --build-arg "PHARO=$pharo" --tag "$name" --file "$here/Dockerfile" "$here/../.." > /dev/null

clean() {
	docker rm --force "$run-worker" "$run-stranger" "$run-pool" > /dev/null 2>&1 || true
	docker network rm "$run" > /dev/null 2>&1 || true
	docker volume rm "$run-files" "$run-secret" > /dev/null 2>&1 || true
}
trap clean EXIT INT TERM

docker network create "$run" > /dev/null
docker volume create "$run-files" > /dev/null
docker volume create "$run-secret" > /dev/null
docker run --rm --volume "$run-secret:/secret" "$name" sh -c \
	'head -c 32 /dev/urandom | base64 > /secret/right; head -c 32 /dev/urandom | base64 > /secret/wrong'

# Both share the directory for temporary files, where the tests write files for
# the workers to read. What the workers write for each other is in /work, which
# is another directory in each container. A worker ends with its pool, and each
# test class starts a pool: so another worker follows. With --init, an ended
# process whose parent has ended goes away, as it does on a real machine.
start_worker() {
	docker run --init --detach --name "$run-$1" --hostname "$1" --network "$run" --memory 1g \
		--volume "$run-files:/tmp" --volume "$run-secret:/secret:ro" "$name" sh -c \
		"mkdir -p /work; while true; do vm/pharo --headless image/Pharo.image distributed-worker --host pool --port 7077 --secret-file /secret/$2 --storage /work && echo 'worked until the end of the pool'; done" \
		> /dev/null
}

start_worker worker right
start_worker stranger wrong

status=0
docker run --init --name "$run-pool" --hostname pool --network "$run" --memory 3g \
	--volume "$run-files:/tmp" --volume "$run-secret:/secret:ro" \
	--env DISTRIBUTED_TEST_PORT=7077 \
	--env DISTRIBUTED_TEST_SECRET_FILE=/secret/right \
	--env DISTRIBUTED_TEST_STORAGE=/work \
	"$name" sh -c \
	'mkdir -p /work
	vm/pharo --headless image/Pharo.image test --junit-xml-output --fail-on-failure "Distributed-Tests" && exit
	echo; echo "The tests that failed:"
	sed -n "/<failure/,/<\/failure>/p; /<error/,/<\/error>/p" Distributed-Tests-Test.xml
	exit 1' || status=$?

echo
echo "What the worker with the right secret said:"
docker logs "$run-worker" 2>&1 | sort | uniq -c
echo "What the worker with the wrong secret said:"
docker logs "$run-stranger" 2>&1 | sort | uniq -c
exit "$status"
