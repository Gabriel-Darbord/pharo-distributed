"
I read the bytes of a file in HDFS, a block at a time and each block with one request. A position in the middle costs nothing: what comes before it is not read.
"
Class {
	#name : 'DsHdfsReadStream',
	#superclass : 'Stream',
	#instVars : [
		'client',
		'path',
		'size',
		'position',
		'block',
		'blockStart',
		'blockSize'
	],
	#category : 'Distributed-Hadoop-Files',
	#package : 'Distributed-Hadoop',
	#tag : 'Files'
}

{ #category : 'instance creation' }
DsHdfsReadStream class >> client: aClient path: aString size: anInteger [

	^ self basicNew
		  initialize;
		  setClient: aClient path: aString size: anInteger;
		  yourself
]

{ #category : 'testing' }
DsHdfsReadStream >> atEnd [

	^ position >= size
]

{ #category : 'accessing' }
DsHdfsReadStream >> blockSize [

	^ blockSize
]

{ #category : 'accessing' }
DsHdfsReadStream >> blockSize: anInteger [

	blockSize := anInteger
]

{ #category : 'open/close' }
DsHdfsReadStream >> close [

	block := #[  ]
]

{ #category : 'initialization' }
DsHdfsReadStream >> initialize [

	super initialize.
	position := 0.
	block := #[  ].
	blockStart := 0.
	blockSize := 4 * 1024 * 1024
]

{ #category : 'testing' }
DsHdfsReadStream >> isBinary [

	^ true
]

{ #category : 'accessing' }
DsHdfsReadStream >> next [

	self atEnd ifTrue: [ ^ nil ].
	^ (self next: 1) first
]

{ #category : 'accessing' }
DsHdfsReadStream >> next: anInteger [
	"Fewer bytes when the file ends before."

	| bytes count |
	bytes := ByteArray new: anInteger.
	count := self readInto: bytes startingAt: 1 count: anInteger.
	^ count = anInteger
		  ifTrue: [ bytes ]
		  ifFalse: [ bytes copyFrom: 1 to: count ]
]

{ #category : 'accessing' }
DsHdfsReadStream >> peek [

	| byte |
	byte := self next.
	byte ifNotNil: [ position := position - 1 ].
	^ byte
]

{ #category : 'positioning' }
DsHdfsReadStream >> position [

	^ position
]

{ #category : 'positioning' }
DsHdfsReadStream >> position: anInteger [

	position := anInteger
]

{ #category : 'private' }
DsHdfsReadStream >> prepareBlock [
	"Have the block that holds the byte at my position."

	(position >= blockStart and: [ position < (blockStart + block size) ]) ifTrue: [ ^ self ].
	block := client read: path from: position size: (blockSize min: size - position).
	blockStart := position.
	block ifEmpty: [ DsHdfsError signal: path , ' is shorter than it was' ]
]

{ #category : 'accessing' }
DsHdfsReadStream >> readInto: aCollection startingAt: start count: anInteger [
	"Answer how many bytes there were."

	| done |
	done := 0.
	[ done < anInteger and: [ self atEnd not ] ] whileTrue: [
			| from count |
			self prepareBlock.
			from := position - blockStart + 1.
			count := block size - from + 1 min: anInteger - done.
			aCollection
				replaceFrom: start + done
				to: start + done + count - 1
				with: block
				startingAt: from.
			position := position + count.
			done := done + count ].
	^ done
]

{ #category : 'initialization' }
DsHdfsReadStream >> setClient: aClient path: aString size: anInteger [

	client := aClient.
	path := aString.
	size := anInteger
]

{ #category : 'accessing' }
DsHdfsReadStream >> size [

	^ size
]

{ #category : 'positioning' }
DsHdfsReadStream >> skip: anInteger [

	self position: position + anInteger
]

{ #category : 'accessing' }
DsHdfsReadStream >> upToEnd [

	^ self next: size - position
]
