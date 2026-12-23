# Hadoop, with Pharo and this library beside it. Used by run.sh, which first builds
# the image that the check of two machines uses.
ARG MACHINE
FROM $MACHINE AS machine

FROM apache/hadoop:3.4.3@sha256:127774dadab40ce84df7ac668a7a8c99945688b3fe336f1388f4477ca33e1529
COPY --from=machine --chown=hadoop /pharo /pharo
COPY --chown=hadoop checks/hadoop/inside.sh checks/hadoop/words.py checks/hadoop/word_count.py /check/

ENV CORE-SITE.XML_fs.defaultFS=hdfs://localhost:8020 \
    HDFS-SITE.XML_dfs.replication=1 \
    HDFS-SITE.XML_dfs.datanode.hostname=localhost \
    MAPRED-SITE.XML_mapreduce.framework.name=local \
    ENSURE_NAMENODE_DIR=/tmp/hadoop-hadoop/dfs/name
CMD ["sh", "/check/inside.sh"]
