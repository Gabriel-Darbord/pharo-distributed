"
I am one partition of an exchange by hash: the parts of the files where the tasks before wrote it. For a join, the others are those of the right side.
"
Class {
	#name : 'DsPartsPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'parts',
		'others'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsPartsPiece class >> parts: aCollection others: anotherCollection [

	^ self new
		  setParts: aCollection asArray others: anotherCollection asArray;
		  yourself
]

{ #category : 'accessing' }
DsPartsPiece >> label [

	^ '{1} parts, {2} records' format: {
			  (parts size + others size).
			  (parts , others inject: 0 into: [ :sum :each | sum + each rows ]) }
]

{ #category : 'accessing' }
DsPartsPiece >> others [

	^ others
]

{ #category : 'accessing' }
DsPartsPiece >> parts [

	^ parts
]

{ #category : 'initialization' }
DsPartsPiece >> setParts: anArray others: anotherArray [

	parts := anArray.
	others := anotherArray
]
