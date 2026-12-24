#!/bin/sh
# Look at the network between a pool and a worker of another machine, and attack
# what goes through it. The machines are containers on one network.
#
#     checks/machines/wire.sh
#
# 1. A capture of a whole job must hold none of its words, and not the secret. The
#    same job without protection shows that the capture finds them.
# 2. openssl s_client must see the protocol and the cipher of docs/machines.md, and
#    must be refused with an older protocol, another cipher, or no certificate.
# 3. A program in between changes, repeats or leaves out what goes through it. Each
#    time the worker must say why it ends, and the waiting task must not run.
#
# PHARO chooses the version: 130, 140 (the default) or 150. Only Docker is needed.
# Everything this makes is removed at the end, except the image of the containers.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
pharo=${PHARO:-140}
name=pharo-distributed-machines-$pharo
run=$name-wire-$$
said=$(mktemp)

# Pharo has no recent virtual machine for Linux on ARM: an ARM computer emulates.
export DOCKER_DEFAULT_PLATFORM=linux/amd64

docker build --quiet --build-arg "PHARO=$pharo" --tag "$name" --file "$here/Dockerfile" "$here/../.." > /dev/null

clean() {
	docker rm --force "$run-worker" "$run-between" "$run-pool" > /dev/null 2>&1 || true
	docker network rm "$run" > /dev/null 2>&1 || true
	rm -f "$said"
}
trap clean EXIT INT TERM

failures=0
fail() {
	echo "FAILED: $*"
	failures=$((failures + 1))
}

on() {
	machine=$1
	shift
	docker exec "$run-$machine" "$@"
}

# The program in between has the network of the pool: it sees all that comes to that
# machine and leaves it, and nothing of what stays inside of it (the pool and its own
# worker talk through another interface).
docker network create "$run" > /dev/null
docker run --init --detach --name "$run-pool" --hostname pool --network "$run" --network-alias pool \
	--memory 2g "$name" sleep 100000 > /dev/null
docker run --init --detach --name "$run-worker" --hostname worker --network "$run" \
	--memory 1g "$name" sleep 100000 > /dev/null
docker run --init --detach --name "$run-between" --network "container:$run-pool" \
	--memory 256m "$name" sleep 100000 > /dev/null
docker cp "$here/wire.py" "$run-between:/wire.py" > /dev/null

secret=$(on pool sh -c 'head -c 32 /dev/urandom | od -An -tx1 | tr -d " \n" | tee /secret')
printf '%s' "$secret" | docker exec -i "$run-worker" sh -c 'mkdir -p /work; cat > /secret; head -c 32 /dev/urandom | base64 > /wrong'

# work [option...]: be a worker, and tell what it says.
work() {
	on worker timeout 240 vm/pharo --headless image/Pharo.image distributed-worker \
		--host pool --storage /work --data-port 7079 "$@" 2>&1
}

pool() {
	on pool vm/pharo --headless image/Pharo.image eval "DsWireCheck new $1" 2>&1
}

wait_for() {
	tries=0
	until on between sh -c "$1" > /dev/null 2>&1; do
		tries=$((tries + 1))
		[ "$tries" -lt 600 ] || { fail "waited too long for: $1"; return 1; }
		sleep 0.2
	done
}

wait_for_port() {
	wait_for "grep -q ':$(printf '%04X' "$1") 00000000:0000 0A' /proc/net/tcp"
}

# capture FILE METHOD [option of the worker]: the job, and all that went through the
# network meanwhile.
capture() {
	file=$1
	method=$2
	shift 2
	docker exec --detach "$run-between" sh -c \
		"exec tcpdump --immediate-mode -B 65536 -i eth0 -U -s 0 -Z root -w /$file 2> /capture.txt"
	wait_for "test -s /$file"
	pool "$method: 7077 secret: '/secret' asFileReference contents; moveMarks" > "$said" &
	job=$!
	wait_for_port 7077
	work --port 7077 --secret-file /secret "$@" > /dev/null || fail "the worker of $file"
	wait "$job" || true
	grep -q "The job moved its words" "$said" || fail "the job of $file: $(cat "$said")"
	on between sh -c 'sleep 2; kill -INT $(pidof tcpdump); while pidof tcpdump; do sleep 0.1; done' > /dev/null
	echo "$file: $(on between stat -c %s "/$file") bytes. $(on between sh -c 'grep packets /capture.txt | paste -s -d ,')"
}

# found FILE TEXT: how many lines of the capture have the text.
found() {
	on between grep --text --count --fixed-strings -e "$2" "/$1" || true
}

echo "1. What a capture holds"
capture unprotected.pcap listenUnprotectedOn --unprotected
capture protected.pcap listenOn
for text in mark-of-the-data mark-of-the-code DsWireCheck collect "$secret"; do
	open=$(found unprotected.pcap "$text")
	closed=$(found protected.pcap "$text")
	shown=$text
	[ "$text" = "$secret" ] && shown="the secret"
	echo "$shown: on $open lines without protection, on $closed with it"
	[ "$closed" -eq 0 ] || fail "$shown is on the network"
done
[ "$(found unprotected.pcap mark-of-the-data)" -gt 0 ] || fail "the capture does not find the data"
[ "$(found unprotected.pcap mark-of-the-code)" -gt 0 ] || fail "the capture does not find the code"

# From here on, one pool waits with one task.
pool "listenOn: 7077 secret: '/secret' asFileReference contents; waitForHonestWorker" > "$said" 2>&1 &
waiting=$!
wait_for_port 7077

# expect WHAT TEXT OUTPUT: the output has the text, and the task has not run.
expect() {
	if printf '%s' "$3" | grep -q -e "$2"; then
		echo "$1: $(printf '%s' "$3" | grep -m 1 -e "$2" | tr -d '\r')"
	else
		fail "$1, expected '$2': $3"
	fi
	if on worker test -e /work/ran; then
		fail "$1: the task ran"
		on worker rm /work/ran
	fi
}

client() {
	on between sh -c "sleep 3 | openssl s_client -connect pool:7077 $* 2>&1" || true
}

echo
echo "2. What openssl s_client says"
answer=$(client)
expect "protocol and cipher" "New, TLSv1.3, Cipher is TLS_AES_256_GCM_SHA384" "$answer"
expect "no certificate" "alert certificate required" "$answer"
expect "TLS 1.2" "alert protocol version" "$(client -tls1_2)"
expect "TLS 1.1" "alert protocol version" "$(client -tls1_1 -cipher ALL:@SECLEVEL=0)"
expect "TLS 1.0" "alert protocol version" "$(client -tls1 -cipher ALL:@SECLEVEL=0)"
expect "another cipher" "alert handshake failure" "$(client -ciphersuites TLS_AES_128_GCM_SHA256)"
on between openssl req -x509 -newkey ed25519 -nodes -subj /CN=pharo-distributed \
	-keyout /other.key -out /other.pem > /dev/null 2>&1
expect "a certificate of somebody else" "alert" "$(client -cert /other.pem -key /other.key)"
expect "no TLS at all" "closed the connection" "$(on between python3 /wire.py plain pool 7077)"

echo
echo "3. What a worker says"
expect "a wrong secret" "does not know the secret" "$(work --port 7077 --secret-file /wrong || true)"
expect "a worker without protection" "only one of them encrypts" "$(work --port 7077 --secret-file /secret --unprotected || true)"
for action in flip-join flip-task repeat-join repeat-task drop-task; do
	on between sh -c "python3 /wire.py relay 7078 127.0.0.1 7077 $action > /relay.txt & echo \$! > /relay.pid"
	wait_for_port 7078
	expect "$action" "What came was changed on its way" "$(work --port 7078 --secret-file /secret || true)"
	on between grep -q "a record of" /relay.txt || fail "$action: nothing was changed"
	on between sh -c 'kill $(cat /relay.pid)'
done

echo
echo "At the end an honest worker, through the same program, which keeps what it sends"
on between sh -c "python3 /wire.py relay 7078 127.0.0.1 7077 keep-/kept > /relay.txt & echo \$! > /relay.pid"
wait_for_port 7078
work --port 7078 --secret-file /secret || fail "the honest worker"
on worker test -e /work/ran || fail "the task did not run"
wait "$waiting" || fail "the pool"
cat "$said"

echo
echo "What it sent, sent again to another pool"
on worker rm -f /work/ran
pool "listenOn: 7077 secret: '/secret' asFileReference contents; waitForHonestWorker" > "$said" 2>&1 &
waiting=$!
wait_for_port 7077
expect "sent again" "closed the connection" "$(on between python3 /wire.py replay pool 7077 /kept)"
work --port 7077 --secret-file /secret || fail "the honest worker"
wait "$waiting" || fail "the pool"
cat "$said"
grep -q "What came was changed on its way" "$said" || fail "the pool did not refuse what was sent again"

echo
[ "$failures" -eq 0 ] || { echo "$failures failures"; exit 1; }
echo "All as documented"
