"
I am a step of a plan: where a DsCollection gets its elements. I hold the nodes before me, and nothing is computed until a job needs my elements. I stay in this image.

My branches are what a job needs to know: each begins where data is read, from a source or from an exchange, and goes through steps that need no exchange.
"
Class {
	#name : 'DsNode',
	#superclass : 'Object',
	#instVars : [
		'label'
	],
	#category : 'Distributed-Plan',
	#package : 'Distributed',
	#tag : 'Plan'
}

{ #category : 'accessing' }
DsNode >> branches [
	"Answer the DsBranch that make my elements, in the order of my partitions."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
DsNode >> label [

	^ label
]

{ #category : 'accessing' }
DsNode >> label: aString [

	label := aString
]

{ #category : 'accessing' }
DsNode >> partitionCount [

	^ self subclassResponsibility
]

{ #category : 'printing' }
DsNode >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: self label;
		nextPut: $)
]
