"
I write sorted runs to one file, as chunks, and keep the first record of each chunk.
"
Class {
	#name : 'DsRunWriter',
	#superclass : 'Object',
	#instVars : [
		'run',
		'chunks',
		'order',
		'runs'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsRunWriter class >> in: aRun order: anOrder [

	^ self new
		  setRun: aRun order: anOrder;
		  yourself
]

{ #category : 'accessing' }
DsRunWriter >> chunks [

	^ chunks
]

{ #category : 'operations' }
DsRunWriter >> close [

	chunks close
]

{ #category : 'operations' }
DsRunWriter >> keepFile [

	chunks file ifNotNil: [ :file | run keep: file ]
]

{ #category : 'initialization' }
DsRunWriter >> setRun: aRun order: anOrder [

	run := aRun.
	order := anOrder.
	runs := OrderedCollection new.
	chunks := DsChunkWriter in: aRun
]

{ #category : 'accessing' }
DsRunWriter >> stored [

	^ DsSortedRuns storage: run storage path: (chunks file ifNotNil: [ :file | file fullName ]) runs: runs asArray
]

{ #category : 'adding' }
DsRunWriter >> writeRun: anArray [
	"Sort the array and write it. A small run has some chunks too, so that its first records say something of the others."

	| start result most |
	anArray isEmpty ifTrue: [ ^ self ].
	order sort: anArray.
	most := anArray size // 32 max: 64.
	result := OrderedCollection new.
	start := 1.
	[ start <= anArray size ] whileTrue: [
			| end |
			end := start + (chunks chunkSize min: most) - 1 min: anArray size.
			result add: (chunks write: (anArray copyFrom: start to: end)) , { (anArray at: start) }.
			start := end + 1 ].
	runs add: result asArray
]
