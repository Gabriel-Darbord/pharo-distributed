"
I write the chunks of a kept partition to a file, and answer the DsPart that reads it.
"
Class {
	#name : 'DsKeptFile',
	#superclass : 'Object',
	#instVars : [
		'file',
		'stream',
		'extents',
		'position'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeptFile class >> on: aFile [
	"The file is made when the first chunk comes."

	^ self new
		  setFile: aFile;
		  yourself
]

{ #category : 'accessing' }
DsKeptFile >> bytes [

	^ position
]

{ #category : 'writing' }
DsKeptFile >> close [

	stream ifNotNil: [ stream close ].
	stream := nil
]

{ #category : 'writing' }
DsKeptFile >> delete [

	self close.
	file ensureDelete
]

{ #category : 'accessing' }
DsKeptFile >> partIn: aStorage [

	^ DsPart storage: aStorage path: file fullName extents: extents
]

{ #category : 'initialization' }
DsKeptFile >> setFile: aFile [

	file := aFile.
	extents := OrderedCollection new.
	position := 0
]

{ #category : 'writing' }
DsKeptFile >> write: bytes rows: anInteger [

	stream ifNil: [
			[ file parent ensureCreateDirectory ]
				on: DirectoryExists
				do: [ :error | "Another worker made it at the same moment" ].
			DsRun open: [ stream := file binaryWriteStream ] ].
	stream nextPutAll: bytes.
	extents add: {
			position.
			bytes size.
			anInteger }.
	position := position + bytes size
]

{ #category : 'writing' }
DsKeptFile >> writeAll: chunks [

	chunks do: [ :each | self write: each value rows: each key ]
]
