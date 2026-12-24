"
I am one branch of a stage in the worker: the reader of its pieces and the steps after it.
"
Class {
	#name : 'DsPipeline',
	#superclass : 'Object',
	#instVars : [
		'reader',
		'steps'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsPipeline class >> for: aBranch [
	"What a worker needs to know of the branch."

	^ self new
		  setReader: aBranch leaf reader steps: aBranch steps;
		  yourself
]

{ #category : 'reading' }
DsPipeline >> beginningOf: aTaskPiece in: aRun [
	"Answer how many steps are done -> the piece to read. My worker may keep the elements after a later step than the pool knows."

	steps size to: aTaskPiece from + 1 by: -1 do: [ :index |
	((steps at: index) keptPieceIn: aRun) ifNotNil: [ :found | ^ index -> found ] ].
	^ aTaskPiece from -> aTaskPiece piece
]

{ #category : 'reading' }
DsPipeline >> read: aTaskPiece in: aRun into: aBlock [
	"Give what the steps make of the piece to the block. The piece may hold others, which are read by pipelines of their own while mine runs."

	| begin count outer |
	outer := aRun position.
	aRun position: aTaskPiece position.
	begin := self beginningOf: aTaskPiece in: aRun.
	count := 0.
	[
		aRun finishingSteps: [
				| next |
				next := (steps allButFirst: begin key) reverse inject: aBlock into: [ :following :step | step into: following in: aRun ].
				begin value readBy: reader in: aRun into: [ :each |
						count := count + 1.
						next value: each ] ] ] ensure: [ aRun counters addRowsRead: (begin value rowsReadOf: count) ].
	aRun position: outer
]

{ #category : 'initialization' }
DsPipeline >> setReader: aReader steps: anArray [

	reader := aReader.
	steps := anArray
]
