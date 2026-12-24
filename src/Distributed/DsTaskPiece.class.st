"
I am what one task works on, as the worker gets it: the number of a branch, the piece, its position in the branch, and the number of steps that are done already, which is not 0 when the piece is a kept partition.
"
Class {
	#name : 'DsTaskPiece',
	#superclass : 'Object',
	#instVars : [
		'branch',
		'from',
		'position',
		'piece'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsTaskPiece class >> branch: anInteger from: stepCount position: anotherInteger piece: aPiece [

	^ self new
		  setBranch: anInteger
		  from: stepCount
		  position: anotherInteger
		  piece: aPiece;
		  yourself
]

{ #category : 'accessing' }
DsTaskPiece >> branch [
	"The number of the branch in its stage."

	^ branch
]

{ #category : 'accessing' }
DsTaskPiece >> from [
	"How many steps of the branch are done in the piece."

	^ from
]

{ #category : 'testing' }
DsTaskPiece >> isKept [
	"Whether the task begins from something that is kept."

	^ piece isKept
]

{ #category : 'accessing' }
DsTaskPiece >> label [

	^ piece label
]

{ #category : 'accessing' }
DsTaskPiece >> piece [

	^ piece
]

{ #category : 'accessing' }
DsTaskPiece >> position [

	^ position
]

{ #category : 'initialization' }
DsTaskPiece >> setBranch: anInteger from: stepCount position: anotherInteger piece: aPiece [

	branch := anInteger.
	from := stepCount.
	position := anotherInteger.
	piece := aPiece
]
