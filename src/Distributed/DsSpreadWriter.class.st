"
I give the partitions an element each in turn. I begin with the one that has the number of the partition I read, so that many short partitions do not all begin with the first. See DsSpreadOutput.
"
Class {
	#name : 'DsSpreadWriter',
	#superclass : 'DsHashWriter',
	#instVars : [
		'last'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'private' }
DsSpreadWriter >> partitionOf: anObject [

	^ last := last \\ partitionCount + 1
]

{ #category : 'initialization' }
DsSpreadWriter >> setRun: aRun partitions: anInteger level: aLevel [

	super setRun: aRun partitions: anInteger level: aLevel.
	last := aRun partition
]
