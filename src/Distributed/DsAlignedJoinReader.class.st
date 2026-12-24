"
I read two pieces, whose keys are the same ones, and give what a DsJoinReader makes of them.
"
Class {
	#name : 'DsAlignedJoinReader',
	#superclass : 'DsNestedReader',
	#instVars : [
		'joiner'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsAlignedJoinReader class >> branches: branches joiner: aJoinReader [
	"The first branch is the left side, the second one the right side."

	^ (self branches: branches)
		  setJoiner: aJoinReader;
		  yourself
]

{ #category : 'private' }
DsAlignedJoinReader >> feedOf: aTaskPiece [

	^ DsPipelineFeed pipeline: (self pipelineOf: aTaskPiece) piece: aTaskPiece
]

{ #category : 'operations' }
DsAlignedJoinReader >> read: aNestedPiece in: aRun into: aBlock [

	joiner
		join: (self feedOf: aNestedPiece pieces first)
		with: (self feedOf: aNestedPiece pieces second)
		level: 1
		in: aRun
		into: aBlock
]

{ #category : 'initialization' }
DsAlignedJoinReader >> setJoiner: aJoinReader [

	joiner := aJoinReader
]
