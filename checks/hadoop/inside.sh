#!/bin/sh
# What run.sh does in the container.
set -eu

work=/tmp/check
mkdir -p "$work"
cd "$work"
pharo="/pharo/vm/pharo --headless /pharo/image/Pharo.image"
failed=0

same() {
	if cmp "$2" "$3"; then echo "The same: $1"; else echo "NOT THE SAME: $1"; failed=1; fi
}

hdfs namenode > namenode.log 2>&1 &
hdfs datanode > datanode.log 2>&1 &
tries=0
until hdfs dfsadmin -report 2> /dev/null | grep -q '^Live datanodes (1)'; do
	tries=$((tries + 1))
	if [ "$tries" -gt 60 ]; then tail -n 40 namenode.log datanode.log; exit 1; fi
	sleep 2
done
hdfs version | head -n 1

echo
echo "The tests of the library, on this HDFS"
DISTRIBUTED_TEST_HDFS=http://localhost:9870 $pharo test --fail-on-failure "Distributed-Hadoop-Tests" > tests.log 2>&1 || failed=1
grep -a ' run, ' tests.log || tail -n 40 tests.log
if [ "$failed" = 1 ]; then tail -c 3000 tests.log; fi

echo
echo "Files"
python3 /check/words.py 20261223 200000 > words.txt
$pharo eval "'$work/words.txt' asFileReference binaryReadStreamDo: [ :in |
	(DsHdfs at: 'http://localhost:9870' user: 'hadoop') / 'from-pharo' / 'words.txt' binaryWriteStreamDo: [ :out |
		[ in atEnd ] whileFalse: [ out nextPutAll: (in next: 65536) ] ] ]" > /dev/null
hdfs dfs -cat /from-pharo/words.txt > read-by-hadoop.txt
same "a file written by Pharo and read by hdfs dfs" words.txt read-by-hadoop.txt

hdfs dfs -mkdir /from-hadoop
hdfs dfs -put words.txt /from-hadoop/words.txt
$pharo eval "'$work/read-by-pharo.txt' asFileReference binaryWriteStreamDo: [ :out |
	(DsHdfs at: 'http://localhost:9870' user: 'hadoop') / 'from-hadoop' / 'words.txt' binaryReadStreamDo: [ :in |
		[ in atEnd ] whileFalse: [ out nextPutAll: (in next: 65536) ] ] ]" > /dev/null
same "a file written by hdfs dfs and read by Pharo" words.txt read-by-pharo.txt

echo
echo "Hadoop Streaming"
hdfs dfs -mkdir /words
split -n l/3 words.txt part-
hdfs dfs -put part-* /words

# The mapper, the combiner or not, and the reducer.
stream() {
	output=$1
	mapper=$2
	reducer=$3
	shift 3
	hadoop jar /opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-*.jar \
		-D mapreduce.job.reduces=2 \
		-input /words -output "/$output" -mapper "$mapper" -reducer "$reducer" "$@" > "$output.log" 2>&1 \
		|| { echo "NOT DONE: $output"; tail -n 60 "$output.log"; exit 1; }
	hdfs dfs -cat "/$output/part-*" | LC_ALL=C sort > "$output.txt"
	echo "$output: $(wc -l < "$output.txt") words, $(awk -F '\t' '{ sum += $2 } END { print sum }' "$output.txt") in all"
}

stream python "python3 /check/word_count.py map" "python3 /check/word_count.py reduce"
stream pharo "$pharo hadoop-streaming map DsWordCount" "$pharo hadoop-streaming reduce DsWordCount"
stream pharo-combined "$pharo hadoop-streaming map DsWordCount" "$pharo hadoop-streaming reduce DsWordCount" \
	-combiner "$pharo hadoop-streaming reduce DsWordCount"
same "the counts of Python and of Pharo" python.txt pharo.txt
same "the counts of Python and of Pharo with a combiner" python.txt pharo-combined.txt

# Hadoop must learn that a task failed.
if hadoop jar /opt/hadoop/share/hadoop/tools/lib/hadoop-streaming-*.jar \
	-input /words -output /missing -mapper "$pharo hadoop-streaming map NoSuchJob" -reducer cat > missing.log 2>&1; then
	echo "NOT RIGHT: a job that does not exist succeeded"
	failed=1
else
	echo "A mapper that fails makes the job fail: $(grep -a -m 1 'no subclass' missing.log)"
fi

exit "$failed"
