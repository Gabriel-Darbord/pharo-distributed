"
I am one side of a join that the same task computes. I give the elements that the steps make, some at once.
"
Class {
	#name : 'DsPipelineFeed',
	#superclass : 'Object',
	#instVars : [
		'pipeline',
		'piece'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsPipelineFeed class >> pipeline: aPipeline piece: aTaskPiece [

	^ self new
		  setPipeline: aPipeline piece: aTaskPiece;
		  yourself
]

{ #category : 'enumerating' }
DsPipelineFeed >> do: aBlock in: aRun [
	"Give each pair to the block."

	pipeline read: piece in: aRun into: aBlock
]

{ #category : 'initialization' }
DsPipelineFeed >> setPipeline: aPipeline piece: aTaskPiece [

	pipeline := aPipeline.
	piece := aTaskPiece
]
