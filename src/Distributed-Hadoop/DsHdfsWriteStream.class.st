"
I write a file of HDFS. The bytes go to a temporary file on this machine first, and to HDFS when I am closed: it wants to know the size before it takes the first byte, and a file can be larger than the memory. The file replaces the one that was there.
"
Class {
	#name : 'DsHdfsWriteStream',
	#superclass : 'Stream',
	#instVars : [
		'client',
		'path',
		'file',
		'stream'
	],
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfsWriteStream class >> client: aClient path: aString [

	^ self basicNew
		  setClient: aClient path: aString;
		  yourself
]

{ #category : 'open/close' }
DsHdfsWriteStream >> close [
	"Send the file."

	stream ifNil: [ ^ self ].
	stream close.
	stream := nil.
	[ file binaryReadStreamDo: [ :bytes | client write: bytes size: file size to: path ] ] ensure: [ file ensureDelete ]
]

{ #category : 'testing' }
DsHdfsWriteStream >> closed [

	^ stream isNil
]

{ #category : 'flushing' }
DsHdfsWriteStream >> flush [
	"Nothing is in HDFS before I am closed."

	
]

{ #category : 'testing' }
DsHdfsWriteStream >> isBinary [

	^ true
]

{ #category : 'accessing' }
DsHdfsWriteStream >> next: count putAll: aCollection startingAt: start [

	stream next: count putAll: aCollection startingAt: start
]

{ #category : 'accessing' }
DsHdfsWriteStream >> nextPut: aByte [

	stream nextPut: aByte
]

{ #category : 'accessing' }
DsHdfsWriteStream >> nextPutAll: aCollection [

	stream nextPutAll: aCollection
]

{ #category : 'initialization' }
DsHdfsWriteStream >> setClient: aClient path: aString [

	client := aClient.
	path := aString.
	file := FileLocator temp asFileReference / ('distributed-hdfs-' , UUID new asString).
	stream := file binaryWriteStream
]
