"
I read one range of sorted runs and give its elements in order. Each run stays in its file: I hold one chunk of each. When there are too many runs for that, I first merge some of them into longer ones.
"
Class {
	#name : 'DsMergeReader',
	#superclass : 'DsReader',
	#instVars : [
		'order'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsMergeReader class >> order: anOrder [

	^ self new
		  setOrder: anOrder;
		  yourself
]

{ #category : 'accessing' }
DsMergeReader >> largestMerge [
	"How many runs are read together. Each holds a chunk in memory and has its file open."

	^ 64
]

{ #category : 'private' }
DsMergeReader >> merge: parts of: aRange in: aRun [
	"Write the elements of these runs as one run. Answer its part."

	| chunks extents records |
	chunks := (DsChunkWriter in: aRun)
		          isSpill: true;
		          yourself.
	extents := OrderedCollection new.
	records := OrderedCollection new.
	self
		merge: parts
		of: aRange
		in: aRun
		do: [ :each |
				records addLast: each.
				records size >= chunks chunkSize ifTrue: [
						extents add: (chunks write: records asArray).
						records := OrderedCollection new ] ].
	records ifNotEmpty: [ extents add: (chunks write: records asArray) ].
	chunks close.
	^ DsPart storage: aRun storage path: (chunks file ifNotNil: [ :file | file fullName ]) extents: extents
]

{ #category : 'private' }
DsMergeReader >> merge: parts of: aRange in: aRun do: aBlock [

	| readers |
	readers := parts collect: [ :each | aRun readerOf: each ].
	(DsMerge
		 of: (readers collectWithIndex: [ :reader :index |
					  DsCursor
						  on: reader
						  range: aRange
						  order: order
						  number: index ])
		 order: order) do: aBlock.
	readers do: [ :each | aRun close: each ]
]

{ #category : 'operations' }
DsMergeReader >> read: aRange in: aRun into: aBlock [

	| parts |
	parts := aRange parts.
	[ parts size > self largestMerge ] whileTrue: [
			parts := (1 to: parts size by: self largestMerge) collect: [ :start |
				         self merge: (parts copyFrom: start to: (start + self largestMerge - 1 min: parts size)) of: aRange in: aRun ] ].
	self
		merge: parts
		of: aRange
		in: aRun
		do: aBlock
]

{ #category : 'initialization' }
DsMergeReader >> setOrder: anOrder [

	order := anOrder
]
