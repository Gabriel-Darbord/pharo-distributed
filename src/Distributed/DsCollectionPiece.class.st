"
I hold a part of a collection of the image that asks. I travel as bytes, written by columns.

	(DsCollectionPiece on: #( 1 2 3 )) do: [ :each | Transcript show: each printString; cr ]
"
Class {
	#name : 'DsCollectionPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'elements',
		'bytes',
		'count'
	],
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'instance creation' }
DsCollectionPiece class >> on: anArray [

	^ self new
		  setElements: anArray;
		  yourself
]

{ #category : 'enumerating' }
DsCollectionPiece >> do: aBlock [

	(elements ifNil: [ DsSerializer objectFrom: bytes ]) do: aBlock
]

{ #category : 'sending' }
DsCollectionPiece >> forTask [
	"Answer me as bytes. They are made when a task needs them, and not kept."

	^ self class new
		  setBytes: (DsSerializer bytesOf: elements) count: count;
		  yourself
]

{ #category : 'accessing' }
DsCollectionPiece >> label [

	^ count printString , ' elements'
]

{ #category : 'initialization' }
DsCollectionPiece >> setBytes: aByteArray count: anInteger [

	bytes := aByteArray.
	count := anInteger
]

{ #category : 'initialization' }
DsCollectionPiece >> setElements: anArray [

	elements := anArray.
	count := anArray size
]
