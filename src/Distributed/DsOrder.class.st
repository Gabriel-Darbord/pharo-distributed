"
I tell which of two elements comes first, with the function of #sorted:, or with #<= when there is none.

	(DsOrder function: #size ascending) is: 'z' before: 'abc'
"
Class {
	#name : 'DsOrder',
	#superclass : 'Object',
	#instVars : [
		'function'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'instance creation' }
DsOrder class >> function: aSortFunction [
	"A block of two arguments, or what #ascending and #descending answer, or a block or a selector that answers what to compare, or nil for the order of #<=."

	^ self new
		  setFunction: (aSortFunction ifNotNil: [ (self sortFunctionFrom: aSortFunction) distributedFunction ]);
		  yourself
]

{ #category : 'private' }
DsOrder class >> sortFunctionFrom: anObject [
	"A block of two arguments answers a boolean here, as for #sorted:, and not a number as for #asSortFunction."

	^ (anObject isBlock and: [ anObject numArgs = 2 ])
		  ifTrue: [ anObject ]
		  ifFalse: [ anObject asSortFunction ]
]

{ #category : 'comparing' }
DsOrder >> is: anObject before: anotherObject [
	"Answer false only when the other one must come first."

	^ function ifNil: [ anObject <= anotherObject ] ifNotNil: [ function value: anObject value: anotherObject ]
]

{ #category : 'comparing' }
DsOrder >> is: anObject strictlyBefore: anotherObject [
	"Answer true when the two cannot be exchanged. The function may answer true or false for two equal elements."

	^ (self is: anObject before: anotherObject) and: [ (self is: anotherObject before: anObject) not ]
]

{ #category : 'accessing' }
DsOrder >> label [

	^ function ifNil: [ 'sorted' ] ifNotNil: [ 'sorted: ' , function distributedLabel ]
]

{ #category : 'initialization' }
DsOrder >> setFunction: aFunctionOrNil [

	function := aFunctionOrNil
]

{ #category : 'operations' }
DsOrder >> sort: anArray [
	"In place. Equal elements stay in their order when the function answers true for them."

	function ifNil: [ anArray sort ] ifNotNil: [ anArray sort: function ]
]
