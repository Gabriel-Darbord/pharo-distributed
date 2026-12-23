"
I am what all the tasks of one stage have in common. The workers get me once. At the place of a branch there are the reader of its pieces and its steps; the output takes the elements.
"
Class {
	#name : 'DsStageProgram',
	#superclass : 'Object',
	#instVars : [
		'readers',
		'steps',
		'output'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStageProgram class >> branches: branches output: anOutput [

	^ self new
		  setReaders: (branches collect: [ :each | each leaf reader ] as: Array)
		  steps: (branches collect: [ :each | each steps ] as: Array)
		  output: anOutput;
		  yourself
]

{ #category : 'private' }
DsStageProgram >> read: aPiece branch: anInteger in: aRun into: aBlock [
	"Give the elements to the first step of the branch, up to the end or until no more are wanted."

	| next count |
	next := (steps at: anInteger) reverse inject: aBlock into: [ :following :step | step into: following in: aRun ].
	count := 0.
	aRun untilStopped: [
			(readers at: anInteger) read: aPiece in: aRun into: [ :each |
					count := count + 1.
					next value: each ].
			aRun finishSteps ].
	aRun counters rowsRead: count
]

{ #category : 'operations' }
DsStageProgram >> run: aPiece branch: anInteger in: aRun [
	"Answer a DsStageResult."

	^ aRun execute: [
			  | target |
			  target := output openIn: aRun.
			  self
				  read: aPiece
				  branch: anInteger
				  in: aRun
				  into: target adder.
			  DsStageResult value: target finish counters: aRun counters ]
]

{ #category : 'initialization' }
DsStageProgram >> setReaders: anArray steps: anotherArray output: anOutput [

	readers := anArray.
	steps := anotherArray.
	output := anOutput
]
