"
I make HDFS a file system of Pharo, so that a FileReference names a file in it and the messages for files work. DsHdfs makes the first reference.

A node is the dictionary that HDFS answers for a file or a directory.
"
Class {
	#name : 'DsHdfsStore',
	#superclass : 'FileSystemStore',
	#instVars : [
		'client'
	],
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfsStore class >> client: aClient [

	^ self new
		  setClient: aClient;
		  yourself
]

{ #category : 'accessing' }
DsHdfsStore class >> delimiter [

	^ $/
]

{ #category : 'accessing' }
DsHdfsStore class >> isCaseSensitive [

	^ true
]

{ #category : 'comparing' }
DsHdfsStore >> = anObject [

	^ self species = anObject species and: [ client = anObject client ]
]

{ #category : 'public' }
DsHdfsStore >> basenameFromEntry: aNode [

	^ aNode at: 'pathSuffix'
]

{ #category : 'private' }
DsHdfsStore >> basicCreationTimeOf: aNode [
	"HDFS keeps the time of the last change only."

	^ self basicModificationTimeOf: aNode
]

{ #category : 'private' }
DsHdfsStore >> basicEntry: aNode path: aPath nodesDo: aBlock [

	(client list: (self stringFromPath: aPath)) do: aBlock
]

{ #category : 'private' }
DsHdfsStore >> basicIsDirectory: aNode [

	^ (aNode at: 'type') = 'DIRECTORY'
]

{ #category : 'private' }
DsHdfsStore >> basicIsFile: aNode [

	^ (aNode at: 'type') = 'FILE'
]

{ #category : 'private' }
DsHdfsStore >> basicIsSymlink: aNode [

	^ (aNode at: 'type') = 'SYMLINK'
]

{ #category : 'private' }
DsHdfsStore >> basicModificationTimeOf: aNode [

	^ DateAndTime fromUnixTime: (aNode at: 'modificationTime') // 1000
]

{ #category : 'private' }
DsHdfsStore >> basicPosixPermissions: aNode [

	^ Integer readFrom: (aNode at: 'permission') radix: 8
]

{ #category : 'private' }
DsHdfsStore >> basicSizeOf: aNode [

	^ aNode at: 'length'
]

{ #category : 'public' }
DsHdfsStore >> checkName: aString fixErrors: aBoolean [

	aString ifEmpty: [ DsHdfsError signal: 'A file needs a name' ].
	^ aString
]

{ #category : 'accessing' }
DsHdfsStore >> client [

	^ client
]

{ #category : 'public' }
DsHdfsStore >> createDirectory: aPath [

	client createDirectory: (self stringFromPath: aPath)
]

{ #category : 'public' }
DsHdfsStore >> delete: aPath [

	client delete: (self stringFromPath: aPath)
]

{ #category : 'public' }
DsHdfsStore >> ensureCreateDirectory: aPath [
	"One request makes the directories above too, and does nothing when they are there."

	self createDirectory: aPath
]

{ #category : 'public' }
DsHdfsStore >> entryFromNode: aNode path: aPath for: aFileSystem [

	^ FileSystemDirectoryEntry fileSystem: aFileSystem path: aPath / (self basenameFromEntry: aNode)
]

{ #category : 'printing' }
DsHdfsStore >> forReferencePrintOn: aStream [

	aStream nextPutAll: 'hdfs@' , client url
]

{ #category : 'accessing' }
DsHdfsStore >> handleClass [

	^ DsHdfsHandle
]

{ #category : 'comparing' }
DsHdfsStore >> hash [

	^ client hash
]

{ #category : 'testing' }
DsHdfsStore >> isHidden: aResolvable attributes: anArray [

	^ aResolvable basename first = $.
]

{ #category : 'testing' }
DsHdfsStore >> isReadable: aPath [
	"Only HDFS knows: it refuses, or not, when someone reads."

	^ self exists: aPath
]

{ #category : 'testing' }
DsHdfsStore >> isWritable: aPath [

	^ self exists: aPath
]

{ #category : 'public' }
DsHdfsStore >> nodeAt: aPath ifPresent: aBlock ifAbsent: anotherBlock [

	^ aBlock value: (client statusOf: (self stringFromPath: aPath) ifAbsent: [ ^ anotherBlock value ])
]

{ #category : 'public' }
DsHdfsStore >> rename: aPath to: anotherPath [

	client rename: (self stringFromPath: aPath) to: (self stringFromPath: anotherPath)
]

{ #category : 'initialization' }
DsHdfsStore >> setClient: aClient [

	client := aClient
]
