"
I am what all the tasks of one stage have in common. The workers get me once. At the place of a branch there are the reader of its pieces and its steps; the output takes the elements.
"
Class {
	#name : 'DsStageProgram',
	#superclass : 'Object',
	#instVars : [
		'pipelines',
		'output'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStageProgram class >> branches: branches output: anOutput [

	^ self new
		  setPipelines: (branches collect: [ :each | DsPipeline for: each ] as: Array) output: anOutput;
		  yourself
]

{ #category : 'running' }
DsStageProgram >> run: aTaskPiece in: aRun [
	"Answer a DsStageResult."

	aRun needsAll: output needsAll.
	^ aRun execute: [
			  | target |
			  target := output openIn: aRun.
			  aRun untilStopped: [ (pipelines at: aTaskPiece branch) read: aTaskPiece in: aRun into: target adder ].
			  DsStageResult value: target finish counters: aRun counters ]
]

{ #category : 'initialization' }
DsStageProgram >> setPipelines: anArray output: anOutput [

	pipelines := anArray.
	output := anOutput
]
