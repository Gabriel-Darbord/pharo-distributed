"
I am what a task answers after it has sorted its elements: the file and, for each sorted run in it, its chunks. A chunk is an array: where it begins, its bytes, its records, and the first of them. The first records are the sample from which the bounds of the ranges are chosen.
"
Class {
	#name : 'DsSortedRuns',
	#superclass : 'Object',
	#instVars : [
		'storage',
		'path',
		'runs'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsSortedRuns class >> storage: aStorage path: aPath runs: anArray [

	^ self new
		  setStorage: aStorage path: aPath runs: anArray;
		  yourself
]

{ #category : 'operations' }
DsSortedRuns >> cutAt: bounds order: anOrder [
	"Answer, for each range between two bounds, the parts of my runs that may hold elements of it. A chunk holds elements from its first record up to the first record of the next chunk, which may be equal."

	| parts |
	parts := (1 to: bounds size + 1) collect: [ :each | OrderedCollection new ].
	runs do: [ :run |
			| from |
			from := 1.
			1 to: bounds size + 1 do: [ :range |
					| end |
					end := range > bounds size
						       ifTrue: [ run size ]
						       ifFalse: [ self lastChunkOf: run before: (bounds at: range) order: anOrder ].
					end >= from ifTrue: [
							(parts at: range) add:
								(DsPart storage: storage path: path extents: ((run copyFrom: from to: end) collect: [ :chunk | chunk first: 3 ])) ].
					from := end max: 1 ] ].
	^ parts
]

{ #category : 'private' }
DsSortedRuns >> lastChunkOf: run before: aBound order: anOrder [
	"Answer the index of the last chunk whose first record comes strictly before the bound, or 0. The first records are in order: look in the middle."

	| low high |
	low := 0.
	high := run size.
	[ low < high ] whileTrue: [
			| middle |
			middle := low + high + 1 // 2.
			(anOrder is: (run at: middle) fourth strictlyBefore: aBound)
				ifTrue: [ low := middle ]
				ifFalse: [ high := middle - 1 ] ].
	^ low
]

{ #category : 'accessing' }
DsSortedRuns >> path [

	^ path
]

{ #category : 'accessing' }
DsSortedRuns >> runs [

	^ runs
]

{ #category : 'initialization' }
DsSortedRuns >> setStorage: aStorage path: aPath runs: anArray [

	storage := aStorage.
	path := aPath.
	runs := anArray
]

{ #category : 'accessing' }
DsSortedRuns >> storage [

	^ storage
]
