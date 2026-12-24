"
I am what one task of a stage works on, as the image of the pool sees it: a branch and one of its pieces. When the task is made I decide where it begins: from the last partition that is kept, or from the piece. There is no piece when all was kept when the stage was prepared.
"
Class {
	#name : 'DsStagePiece',
	#superclass : 'Object',
	#instVars : [
		'branch',
		'number',
		'position',
		'piece'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsStagePiece class >> branch: aBranch number: anInteger position: anotherInteger piece: aPieceOrNil [

	^ self new
		  setBranch: aBranch
		  number: anInteger
		  position: anotherInteger
		  piece: aPieceOrNil;
		  yourself
]

{ #category : 'private' }
DsStagePiece >> begin: aPiece after: stepCount [

	^ DsTaskPiece
		  branch: number
		  from: stepCount
		  position: position
		  piece: aPiece
]

{ #category : 'sending' }
DsStagePiece >> forTask: aPlacement [
	"Answer the DsTaskPiece that travels with the task. It begins as late in the branch as what is kept allows. Answer nil when there is nothing to begin from: all was kept, and some of it has gone."

	branch keepPoints reverseDo: [ :each |
		(each pieceAt: position for: aPlacement) ifNotNil: [ :found | ^ self begin: found after: each stepIndex ] ].
	^ piece ifNotNil: [ (piece forTask: aPlacement) ifNotNil: [ :found | self begin: found after: 0 ] ]
]

{ #category : 'accessing' }
DsStagePiece >> keepPointsAndIndexesDo: aBlock [

	branch keepPoints do: [ :each | aBlock value: each value: (each indexAt: position) ].
	piece ifNotNil: [ piece keepPointsAndIndexesDo: aBlock ]
]

{ #category : 'initialization' }
DsStagePiece >> setBranch: aBranch number: anInteger position: anotherInteger piece: aPieceOrNil [

	branch := aBranch.
	number := anInteger.
	position := anotherInteger.
	piece := aPieceOrNil
]
