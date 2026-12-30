"
I take the elements of one partition for a DsKeepStep. I write them in chunks, which stay in memory while the DsKeptStore has room. Then I write them to a file, or give up when the user wants the partition to be computed again. Each element goes on to the next step, whatever happens.
"
Class {
	#name : 'DsKeptWriter',
	#superclass : 'Object',
	#instVars : [
		'run',
		'store',
		'step',
		'index',
		'next',
		'buffer',
		'count',
		'chunkSize',
		'chunks',
		'rows',
		'bytes',
		'file',
		'isOver',
		'lock'
	],
	#category : 'Distributed-Keeping',
	#package : 'Distributed',
	#tag : 'Keeping'
}

{ #category : 'instance creation' }
DsKeptWriter class >> step: aStep index: anInteger next: aBlock in: aRun [
	"The block takes the elements for the next step."

	^ self new
		  setStep: aStep
		  index: anInteger
		  next: aBlock
		  run: aRun;
		  yourself
]

{ #category : 'writing' }
DsKeptWriter >> add: anObject [

	isOver ifTrue: [ ^ next value: anObject ].
	count := count + 1.
	buffer at: count put: anObject.
	count = chunkSize ifTrue: [ self flush ]
]

{ #category : 'closing' }
DsKeptWriter >> close [
	"The task is over. A partition whose end did not come is not kept."

	lock critical: [ isOver ifFalse: [ self giveUp ] ]
]

{ #category : 'writing' }
DsKeptWriter >> finish [
	"All the elements have come: the partition counts as kept from now on."

	self flush.
	lock critical: [
			file ifNotNil: [ self write: [ file close ] ].
			isOver ifFalse: [ self handOver ] ].
	run close: self
]

{ #category : 'writing' }
DsKeptWriter >> flush [
	"The next steps get the elements when they are written: from then on they may change them."

	| elements encoded |
	count = 0 ifTrue: [ ^ self ].
	elements := buffer first: count.
	encoded := DsSerializer bytesOf: elements.
	self keep: encoded rows: count.
	chunkSize := DsChunkWriter sizeAfter: count bytes: encoded size.
	buffer := Array new: chunkSize.
	count := 0.
	elements do: next
]

{ #category : 'private' }
DsKeptWriter >> forgetChunks [

	store release: bytes.
	bytes := 0.
	chunks := OrderedCollection new
]

{ #category : 'private' }
DsKeptWriter >> giveUp [
	"The next steps still get all the elements."

	isOver := true.
	self forgetChunks.
	file ifNotNil: [ file delete ].
	file := nil
]

{ #category : 'private' }
DsKeptWriter >> handOver [

	isOver := true.
	file
		ifNil: [
				store add: (DsKeptData
						 id: step id
						 index: index
						 chunks: chunks
						 goesToDisk: step goesToDisk) ]
		ifNotNil: [ store addFile: file for: step index: index ]
]

{ #category : 'writing' }
DsKeptWriter >> keep: encoded rows: anInteger [
	"When the task is cancelled meanwhile, what I took of the store is still counted, and #close gives it back."

	lock critical: [ isOver ifFalse: [ self store: encoded rows: anInteger ] ]
]

{ #category : 'initialization' }
DsKeptWriter >> setStep: aStep index: anInteger next: aBlock run: aRun [

	step := aStep.
	index := anInteger.
	next := aBlock.
	run := aRun.
	store := aRun keptStore.
	lock := DsLock new.
	chunkSize := 256.
	count := 0.
	buffer := Array new: chunkSize.
	chunks := OrderedCollection new.
	bytes := 0.
	rows := 0.
	isOver := false
]

{ #category : 'private' }
DsKeptWriter >> store: encoded rows: anInteger [

	rows := rows + anInteger.
	file ifNotNil: [ ^ self write: [ file write: encoded rows: anInteger ] ].
	(store reserve: encoded size for: step) ifTrue: [
			bytes := bytes + encoded size.
			^ chunks addLast: anInteger -> encoded ].
	step goesToDisk ifFalse: [ ^ self giveUp ].
	file := store newFileOf: step id index: index.
	self write: [
			file writeAll: chunks.
			file write: encoded rows: anInteger ].
	self forgetChunks
]

{ #category : 'writing' }
DsKeptWriter >> write: aBlock [
	"When the disk is full the partition is not kept, and the task goes on."

	aBlock
		on: Error
		do: [ :error | self giveUp ]
]
