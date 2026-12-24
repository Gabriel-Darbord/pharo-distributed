"
I am what a DsKept knows of one partition: its size, the workers that have it in memory, the file that holds it, and how many tasks began from it.
"
Class {
	#name : 'DsKeptRecord',
	#superclass : 'Object',
	#instVars : [
		'index',
		'rows',
		'bytes',
		'copies',
		'part',
		'uses'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeptRecord class >> index: anInteger [

	^ self new
		  setIndex: anInteger;
		  yourself
]

{ #category : 'changing' }
DsKeptRecord >> addPart: aPart [
	"Two workers may write the same partition at the same moment. One file is enough: answer the new one when there is one already, and nil when I take it."

	part ifNil: [
			self part: aPart.
			^ nil ].
	^ (self isIn: aPart storage path: aPart path) ifFalse: [ aPart ]
]

{ #category : 'changing' }
DsKeptRecord >> addUse [

	uses := uses + 1
]

{ #category : 'accessing' }
DsKeptRecord >> bytes [

	^ bytes
]

{ #category : 'changing' }
DsKeptRecord >> forgetPlace: aPlace [

	copies := copies reject: [ :each | each value holder = aPlace ]
]

{ #category : 'changing' }
DsKeptRecord >> forgetStorage: aStorage path: aPathOrNil [

	(self isIn: aStorage path: aPathOrNil) ifTrue: [ part := nil ]
]

{ #category : 'changing' }
DsKeptRecord >> forgetWorker: aWorker [

	copies := copies reject: [ :each | each key == aWorker ]
]

{ #category : 'accessing' }
DsKeptRecord >> holders [
	"The workers that have it in memory. There are several when a task ran twice."

	^ copies collect: [ :each | each key ]
]

{ #category : 'accessing' }
DsKeptRecord >> index [

	^ index
]

{ #category : 'initialization' }
DsKeptRecord >> initialize [

	super initialize.
	rows := 0.
	bytes := 0.
	uses := 0.
	copies := #(  )
]

{ #category : 'testing' }
DsKeptRecord >> isIn: aStorage path: aPathOrNil [

	^ part isNotNil and: [ part storage = aStorage and: [ aPathOrNil isNil or: [ part path = aPathOrNil ] ] ]
]

{ #category : 'testing' }
DsKeptRecord >> isThere [

	^ copies isNotEmpty or: [ part isNotNil ]
]

{ #category : 'accessing' }
DsKeptRecord >> part [
	"The DsPart that reads the file, or nil."

	^ part
]

{ #category : 'changing' }
DsKeptRecord >> part: aPart [
	"All of the partition is in a file."

	part := aPart.
	rows := aPart rows.
	bytes := aPart bytes
]

{ #category : 'reading' }
DsKeptRecord >> pieceFor: aPlacement [
	"Answer how a task reads the partition, and add the places where it should run. Answer nil when it has gone."

	| inMemory file |
	inMemory := copies.
	file := part.
	inMemory ifNotEmpty: [
			inMemory do: [ :each | aPlacement addWorker: each key bytes: bytes ].
			^ DsKeptPiece part: inMemory first value ].
	^ file ifNotNil: [
			  aPlacement addStorage: file storage bytes: bytes.
			  DsKeptPiece part: file ]
]

{ #category : 'printing' }
DsKeptRecord >> placeText [
	"Where it is, for people."

	^ ', ' join: (self holders collect: [ :each | each name ]) , (part ifNil: [ #(  ) ] ifNotNil: [ { 'disk' } ])
]

{ #category : 'printing' }
DsKeptRecord >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: index;
		nextPutAll: ', ';
		print: rows;
		nextPutAll: ' records in ';
		nextPutAll: self placeText;
		nextPut: $)
]

{ #category : 'accessing' }
DsKeptRecord >> rows [

	^ rows
]

{ #category : 'initialization' }
DsKeptRecord >> setIndex: anInteger [

	index := anInteger
]

{ #category : 'accessing' }
DsKeptRecord >> uses [
	"How many tasks began from it."

	^ uses
]

{ #category : 'changing' }
DsKeptRecord >> worker: aWorker changed: aChange [
	"Answer the DsPart of a file that is not needed, or nil."

	self forgetWorker: aWorker.
	aChange first = #gone ifTrue: [ ^ nil ].
	aChange first = #disk ifTrue: [ ^ self addPart: aChange sixth ].
	rows := aChange fourth.
	bytes := aChange fifth.
	copies := copies copyWith: aWorker -> aChange sixth.
	^ nil
]
