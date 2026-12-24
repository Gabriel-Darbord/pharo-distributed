"
I am one partition in a DsKeptStore: its chunks as bytes.
"
Class {
	#name : 'DsKeptData',
	#superclass : 'Object',
	#instVars : [
		'id',
		'index',
		'chunks',
		'rows',
		'bytes',
		'goesToDisk',
		'serial',
		'lastUse'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeptData class >> id: anInteger index: anotherInteger chunks: aCollection goesToDisk: aBoolean [
	"The chunks are associations: how many records -> the bytes."

	^ self new
		  setId: anInteger
		  index: anotherInteger
		  chunks: aCollection
		  goesToDisk: aBoolean;
		  yourself
]

{ #category : 'accessing' }
DsKeptData >> bytes [

	^ bytes
]

{ #category : 'accessing' }
DsKeptData >> chunkAt: anInteger [

	^ (chunks at: anInteger) value
]

{ #category : 'accessing' }
DsKeptData >> chunks [
	"An association for each: how many records -> the bytes."

	^ chunks
]

{ #category : 'testing' }
DsKeptData >> goesToDisk [

	^ goesToDisk
]

{ #category : 'accessing' }
DsKeptData >> id [

	^ id
]

{ #category : 'accessing' }
DsKeptData >> index [

	^ index
]

{ #category : 'accessing' }
DsKeptData >> key [

	^ {
		  id.
		  index }
]

{ #category : 'accessing' }
DsKeptData >> lastUse [

	^ lastUse
]

{ #category : 'accessing' }
DsKeptData >> lastUse: anInteger [

	lastUse := anInteger
]

{ #category : 'accessing' }
DsKeptData >> rows [

	^ rows
]

{ #category : 'accessing' }
DsKeptData >> serial [

	^ serial
]

{ #category : 'accessing' }
DsKeptData >> serial: anInteger [
	"The number that my store gave me."

	serial := anInteger
]

{ #category : 'initialization' }
DsKeptData >> setId: anInteger index: anotherInteger chunks: aCollection goesToDisk: aBoolean [

	id := anInteger.
	index := anotherInteger.
	chunks := aCollection asArray.
	goesToDisk := aBoolean.
	rows := chunks inject: 0 into: [ :sum :each | sum + each key ].
	bytes := chunks inject: 0 into: [ :sum :each | sum + each value size ].
	serial := 0.
	lastUse := 0
]
