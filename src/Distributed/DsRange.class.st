"
I am one partition of a sorted collection: what is not before the low bound, and is before the high one. My parts are the chunks of each run that may hold such elements.
"
Class {
	#name : 'DsRange',
	#superclass : 'Object',
	#instVars : [
		'parts',
		'low',
		'high',
		'hasLow',
		'hasHigh'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsRange class >> parts: aCollection [

	^ self new
		  setParts: aCollection asArray;
		  yourself
]

{ #category : 'sending' }
DsRange >> forTask [

	^ self
]

{ #category : 'accessing' }
DsRange >> high: anObject [

	high := anObject.
	hasHigh := true
]

{ #category : 'testing' }
DsRange >> is: anObject aboveIn: anOrder [
	"Whether the element belongs to a range after me."

	^ hasHigh and: [ (anOrder is: anObject strictlyBefore: high) not ]
]

{ #category : 'testing' }
DsRange >> is: anObject belowIn: anOrder [
	"Whether the element belongs to a range before me."

	^ hasLow and: [ anOrder is: anObject strictlyBefore: low ]
]

{ #category : 'accessing' }
DsRange >> label [

	^ parts size printString , ' parts of sorted runs'
]

{ #category : 'accessing' }
DsRange >> low: anObject [

	low := anObject.
	hasLow := true
]

{ #category : 'accessing' }
DsRange >> parts [

	^ parts
]

{ #category : 'initialization' }
DsRange >> setParts: aCollection [

	parts := aCollection.
	hasLow := false.
	hasHigh := false
]
