"
I read the pieces of a DsNestedPiece one after the other, each through the steps of its branch.
"
Class {
	#name : 'DsNestedReader',
	#superclass : 'DsReader',
	#instVars : [
		'pipelines'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsNestedReader class >> branches: branches [

	^ self new
		  setBranches: branches;
		  yourself
]

{ #category : 'private' }
DsNestedReader >> pipelineOf: aTaskPiece [

	^ pipelines at: aTaskPiece branch
]

{ #category : 'operations' }
DsNestedReader >> read: aNestedPiece in: aRun into: aBlock [

	aNestedPiece pieces do: [ :each | (self pipelineOf: each) read: each in: aRun into: aBlock ]
]

{ #category : 'initialization' }
DsNestedReader >> setBranches: branches [

	pipelines := branches collect: [ :each | DsPipeline for: each ] as: Array
]
