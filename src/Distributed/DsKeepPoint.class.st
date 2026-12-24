"
I say that after some step of a DsBranch its elements are kept. A task can begin there when its partition is there. The offset is what I add to the position of a piece in the branch to get the number of its partition.
"
Class {
	#name : 'DsKeepPoint',
	#superclass : 'Object',
	#instVars : [
		'kept',
		'offset',
		'stepIndex'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'instance creation' }
DsKeepPoint class >> kept: aKept offset: anInteger stepIndex: anotherInteger [

	^ self new
		  setKept: aKept offset: anInteger stepIndex: anotherInteger;
		  yourself
]

{ #category : 'accessing' }
DsKeepPoint >> indexAt: position [
	"The number of the partition that the piece at this position gives."

	^ offset + position
]

{ #category : 'accessing' }
DsKeepPoint >> kept [

	^ kept
]

{ #category : 'planning' }
DsKeepPoint >> pieceAt: position for: aPlacement [
	"Answer the kept partition, or nil when it is not there."

	^ kept pieceAt: (self indexAt: position) for: aPlacement
]

{ #category : 'initialization' }
DsKeepPoint >> setKept: aKept offset: anInteger stepIndex: anotherInteger [

	kept := aKept.
	offset := anInteger.
	stepIndex := anotherInteger
]

{ #category : 'accessing' }
DsKeepPoint >> stepIndex [
	"How many steps are done where the elements are kept."

	^ stepIndex
]
