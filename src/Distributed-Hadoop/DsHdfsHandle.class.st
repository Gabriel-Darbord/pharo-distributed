"
I am what a FileReference to HDFS opens. I answer the stream that reads or writes the file.
"
Class {
	#name : 'DsHdfsHandle',
	#superclass : 'Object',
	#instVars : [
		'reference'
	],
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfsHandle class >> open: aFileReference writable: aBoolean [
	"HDFS needs to know only when I am asked for a stream."

	^ self new
		  setReference: aFileReference;
		  yourself
]

{ #category : 'streams' }
DsHdfsHandle >> binaryReadStream [

	^ DsHdfsReadStream client: self client path: self path size: reference size
]

{ #category : 'streams' }
DsHdfsHandle >> binaryWriteStream [

	^ DsHdfsWriteStream client: self client path: self path
]

{ #category : 'accessing' }
DsHdfsHandle >> client [

	^ reference fileSystem store client
]

{ #category : 'accessing' }
DsHdfsHandle >> path [

	^ reference fullName
]

{ #category : 'initialization' }
DsHdfsHandle >> setReference: aFileReference [

	reference := aFileReference
]
